#ifndef WIN_EXAMPLE_HOST_ICON_H_
#define WIN_EXAMPLE_HOST_ICON_H_

#include <windows.h>

#include "reader.h"

namespace host {

// Borrowed icon, returned as PNG or null if the image is unavailable.
Value IconPng(HICON icon);

}  // namespace host

#endif  // WIN_EXAMPLE_HOST_ICON_H_
