#requires -Version 7.2
# 供 native.ps1 加载。-Probe 只在无窗口子进程中验证线程所属桌面，不创建窗口。
param([string]$Probe)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw '仅支持 Windows；没有交互桌面回退路径。' }

if (!('MountDesktop' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

// STARTUPINFO.lpDesktop 指定独立桌面，且绝不向子进程继承其他桌面句柄。
// 仅查询输入桌面的名称，不切换桌面，不读写用户窗口或焦点。
public sealed class MountDesktop : IDisposable {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct Startup {
        public int size;
        public string reserved, desktop, title;
        public int x, y, width, height, columns, rows, fill, flags;
        public short show, reservedBytes;
        public IntPtr reservedData, input, output, error;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct Child {
        public IntPtr process, thread;
        public int pid, tid;
    }

    [DllImport("user32", SetLastError=true, CharSet=CharSet.Unicode)]
    static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr mode, int flags, int access, IntPtr security);
    [DllImport("user32", SetLastError=true)]
    static extern IntPtr OpenInputDesktop(int flags, bool inherit, int access);
    [DllImport("user32", SetLastError=true, CharSet=CharSet.Unicode)]
    static extern bool GetUserObjectInformation(IntPtr obj, int index, StringBuilder value, int bytes, out int needed);
    [DllImport("user32", SetLastError=true)]
    static extern IntPtr GetThreadDesktop(int tid);
    [DllImport("user32", SetLastError=true)]
    static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("kernel32")]
    static extern int GetCurrentThreadId();
    [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)]
    static extern bool CreateProcess(string app, StringBuilder args, IntPtr ps, IntPtr ts, bool inherit,
        int flags, IntPtr environment, string cwd, ref Startup startup, out Child child);
    [DllImport("kernel32")]
    static extern bool CloseHandle(IntPtr handle);

    const int ReadObjects = 1, CreateWindow = 2, NameIndex = 2;
    const int NoWindow = 0x08000000, UseShowWindow = 1;
    IntPtr handle;
    public readonly string Name = "Mount-" + Guid.NewGuid().ToString("N");

    static string ReadName(IntPtr desktop) {
        var name = new StringBuilder(256);
        if (desktop == IntPtr.Zero ||
            !GetUserObjectInformation(desktop, NameIndex, name, name.Capacity * 2, out _))
            throw new Win32Exception();
        return name.ToString();
    }

    static void Check(IntPtr desktop, string expected) {
        if (ReadName(desktop) != expected) throw new InvalidOperationException("unexpected desktop");
        var active = OpenInputDesktop(0, false, ReadObjects);
        if (active == IntPtr.Zero) throw new Win32Exception();
        try {
            if (String.Equals(ReadName(active), expected, StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("refusing input desktop");
        } finally { CloseDesktop(active); }
    }

    public static void Verify(string expected) {
        Check(GetThreadDesktop(GetCurrentThreadId()), expected);
    }

    public MountDesktop() {
        handle = CreateDesktop(Name, IntPtr.Zero, IntPtr.Zero, 0, ReadObjects | CreateWindow, IntPtr.Zero);
        if (handle == IntPtr.Zero) throw new Win32Exception();
        try { Check(handle, Name); } catch { Dispose(); throw; }
    }

    public Process Start(string executable, string arguments) {
        Check(handle, Name);
        var startup = new Startup { size = Marshal.SizeOf<Startup>(), desktop = Name, flags = UseShowWindow };
        var command = new StringBuilder("\"" + executable + "\" " + arguments);
        if (!CreateProcess(executable, command, IntPtr.Zero, IntPtr.Zero, false, NoWindow, IntPtr.Zero,
                Path.GetDirectoryName(executable), ref startup, out var child))
            throw new Win32Exception();
        try {
            var process = Process.GetProcessById(child.pid);
            _ = process.Handle;
            return process;
        } finally {
            CloseHandle(child.thread);
            CloseHandle(child.process);
        }
    }

    public void Dispose() {
        if (handle != IntPtr.Zero && !CloseDesktop(handle)) throw new Win32Exception();
        handle = IntPtr.Zero;
    }
}
'@
}
if ($Probe) { [MountDesktop]::Verify($Probe) }
