#include "icon.h"

#include <windows.h>
#include <shellapi.h>
#include <shlwapi.h>
#include <wincodec.h>
#include <wrl/client.h>

#include <utility>

namespace host {
using Microsoft::WRL::ComPtr;

// Convert only small system icons to lossless PNG. Flutter can then use the
// same image pipeline as the rest of the example, including alpha handling.
Value IconPng(HICON icon) {
  ComPtr<IWICImagingFactory> factory;
  ComPtr<IWICBitmap> bitmap;
  ComPtr<IWICBitmapEncoder> encoder;
  ComPtr<IWICBitmapFrameEncode> frame;
  ComPtr<IStream> stream;
  stream.Attach(SHCreateMemStream(nullptr, 0));
  if (!stream ||
      FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory))) ||
      FAILED(factory->CreateBitmapFromHICON(icon, &bitmap)) ||
      FAILED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr, &encoder)) ||
      FAILED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache)) ||
      FAILED(encoder->CreateNewFrame(&frame, nullptr)) ||
      FAILED(frame->Initialize(nullptr)) ||
      FAILED(frame->WriteSource(bitmap.Get(), nullptr)) ||
      FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return Value();
  }
  STATSTG info{};
  if (FAILED(stream->Stat(&info, STATFLAG_NONAME)) ||
      info.cbSize.QuadPart == 0 || info.cbSize.QuadPart > 1024 * 1024 ||
      FAILED(stream->Seek({}, STREAM_SEEK_SET, nullptr))) {
    return Value();
  }
  std::vector<uint8_t> bytes(info.cbSize.LowPart);
  ULONG read = 0;
  if (FAILED(stream->Read(bytes.data(), info.cbSize.LowPart, &read)) ||
      read != info.cbSize.LowPart) {
    return Value();
  }
  return Value(std::move(bytes));
}

Reply FileType(const std::string& extension) {
  // No file path is passed to the Shell: do not resolve shortcuts, download
  // cloud content or load an executable just to draw its icon.
  if (extension.size() < 2 || extension.size() > 33 || extension[0] != '.' ||
      extension.find_first_not_of(
          "abcdefghijklmnopqrstuvwxyz0123456789_+-", 1) != std::string::npos) {
    return Reply::Fail("extension");
  }
  const std::wstring suffix(extension.begin(), extension.end());
  SHFILEINFOW info{};
  if (!SHGetFileInfoW(suffix.c_str(), FILE_ATTRIBUTE_NORMAL, &info,
                      sizeof(info), SHGFI_USEFILEATTRIBUTES | SHGFI_TYPENAME |
                                        SHGFI_ICON | SHGFI_SMALLICON)) {
    return Reply::Fail("icon");
  }
  Value png;
  if (info.hIcon) {
    png = IconPng(info.hIcon);
    DestroyIcon(info.hIcon);
  }
  return {Value(List{Value(Utf8(info.szTypeName)), std::move(png)})};
}

}  // namespace host
