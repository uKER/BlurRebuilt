// [Blur2PC] T273: the retail texture uploaders (Texture2DUtils, Texture3DUtils,
// TextureCubeUtils) write a whole packed mip into a locked texture with one
// memcpy. Drive the game's Display2 lock/unlock the same way and compare the
// GPU texture with the packed source, for sizes where the driver pads staging
// rows (16^3 and narrow 2D on NVIDIA; the AMD report's 32^3 colour LUT).
#include "StdAfx.h"
#include "Display/Device/D3D11/D3D11Device.h"
#include "Display2/Context/D3D11Context.h"
#include <cstdio>
#include <cstring>
#include <vector>

using Microsoft::WRL::ComPtr;

static U32 Texel(U32 x, U32 y, U32 z) { return 0xff000000u | (x * 7 + 1) << 16 | (y * 13 + 3) << 8 | (z * 29 + 5); }

static bool ReadBack(Display::D3D11::C_D3D11Device& device, ID3D11Resource* texture, bool volume,
	U32 w, U32 h, U32 d, U32* outNativeRow)
{
	ComPtr<ID3D11Resource> staging;
	if (volume)
	{
		D3D11_TEXTURE3D_DESC desc = {w, h, d, 1, DXGI_FORMAT_B8G8R8A8_UNORM, D3D11_USAGE_STAGING, 0, D3D11_CPU_ACCESS_READ, 0};
		ComPtr<ID3D11Texture3D> t; if (FAILED(device.Device()->CreateTexture3D(&desc, nullptr, &t))) return false; staging = t;
	}
	else
	{
		D3D11_TEXTURE2D_DESC desc = {w, h, 1, 1, DXGI_FORMAT_B8G8R8A8_UNORM, {1, 0}, D3D11_USAGE_STAGING, 0, D3D11_CPU_ACCESS_READ, 0};
		ComPtr<ID3D11Texture2D> t; if (FAILED(device.Device()->CreateTexture2D(&desc, nullptr, &t))) return false; staging = t;
	}
	device.Context()->CopyResource(staging.Get(), texture);
	D3D11_MAPPED_SUBRESOURCE mapped = {};
	if (FAILED(device.Context()->Map(staging.Get(), 0, D3D11_MAP_READ, 0, &mapped))) return false;
	*outNativeRow = mapped.RowPitch;
	unsigned bad = 0;
	for (U32 z = 0; z < d; ++z)
		for (U32 y = 0; y < h; ++y)
			for (U32 x = 0; x < w; ++x)
			{
				const U32 got = *reinterpret_cast<const U32*>(static_cast<const U8*>(mapped.pData) + z * mapped.DepthPitch + y * mapped.RowPitch + x * 4);
				if (got != Texel(x, y, z) && bad++ < 3)
					std::printf("  mismatch at (%u,%u,%u): got %08x want %08x\n", x, y, z, got, Texel(x, y, z));
			}
	device.Context()->Unmap(staging.Get(), 0);
	return bad == 0;
}

static bool CheckVolume(Display::D3D11::C_D3D11Device& device, U32 s)
{
	D3D11_TEXTURE3D_DESC desc = {s, s, s, 1, DXGI_FORMAT_B8G8R8A8_UNORM, D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE, 0, 0};
	ComPtr<ID3D11Texture3D> texture;
	if (FAILED(device.Device()->CreateTexture3D(&desc, nullptr, &texture))) return false;
	std::vector<U32> packed(s * s * s);
	for (U32 z = 0; z < s; ++z) for (U32 y = 0; y < s; ++y) for (U32 x = 0; x < s; ++x) packed[(z * s + y) * s + x] = Texel(x, y, z);
	Display2::C_Texture wrapper;
	wrapper.m_pd3dTexture = texture.Get();
	Display2::C_LockedBox box = wrapper.LockBox3D(0);
	if (!box.GetBits()) { wrapper.m_pd3dTexture = nullptr; return false; }
	const S32 row = box.GetRowPitch(), slice = box.GetSlicePitch();
	std::memcpy(box.GetBits(), packed.data(), packed.size() * 4); // Texture3DUtils.cpp UploadTexture3D
	wrapper.UnlockBox3D(0);
	wrapper.m_pd3dTexture = nullptr;
	U32 nativeRow = 0;
	const bool ok = ReadBack(device, texture.Get(), true, s, s, s, &nativeRow);
	std::printf("3D %u^3: lock row %d slice %d, readback row %u: %s\n", s, row, slice, nativeRow, ok ? "PASS" : "FAIL");
	return ok;
}

static bool CheckRect(Display::D3D11::C_D3D11Device& device, U32 w, U32 h)
{
	D3D11_TEXTURE2D_DESC desc = {w, h, 1, 1, DXGI_FORMAT_B8G8R8A8_UNORM, {1, 0}, D3D11_USAGE_DEFAULT, D3D11_BIND_SHADER_RESOURCE, 0, 0};
	ComPtr<ID3D11Texture2D> texture;
	if (FAILED(device.Device()->CreateTexture2D(&desc, nullptr, &texture))) return false;
	std::vector<U32> packed(w * h);
	for (U32 y = 0; y < h; ++y) for (U32 x = 0; x < w; ++x) packed[y * w + x] = Texel(x, y, 0);
	Display2::C_Texture wrapper;
	wrapper.m_pd3dTexture = texture.Get();
	Display2::C_LockedRect rect = wrapper.LockRect2D(0);
	if (!rect.GetBits()) { wrapper.m_pd3dTexture = nullptr; return false; }
	const S32 pitch = rect.GetPitch();
	std::memcpy(rect.GetBits(), packed.data(), packed.size() * 4); // Texture2DUtils.cpp
	wrapper.UnlockRect2D(0);
	wrapper.m_pd3dTexture = nullptr;
	U32 nativeRow = 0;
	const bool ok = ReadBack(device, texture.Get(), false, w, h, 1, &nativeRow);
	std::printf("2D %ux%u: lock pitch %d, readback row %u: %s\n", w, h, pitch, nativeRow, ok ? "PASS" : "FAIL");
	return ok;
}

int main()
{
	Display::D3D11::C_D3D11Device device;
	if (FAILED(device.Initialise())) { std::printf("no device\n"); return 1; }
	bool ok = true;
	for (U32 s : {16u, 32u, 64u}) ok &= CheckVolume(device, s);
	for (U32 w : {1u, 4u, 16u, 50u, 256u}) ok &= CheckRect(device, w, 8);
	std::printf("%s\n", ok ? "ALL PASS" : "FAILURES");
	return ok ? 0 : 1;
}
