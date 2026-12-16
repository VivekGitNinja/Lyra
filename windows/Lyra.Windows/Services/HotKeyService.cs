using System.Runtime.InteropServices;

namespace Lyra.Windows.Services;

/// <summary>
/// Global hotkeys via Win32 RegisterHotKey on a message-only window
/// running its own message loop. Mirrors the macOS hotkeys:
/// Ctrl+Win+N night mode, Ctrl+Win+Space play/pause,
/// Ctrl+Win+Left/Right prev/next, Ctrl+Win+V visualizer, Ctrl+Win+G glow.
/// Registration failures are non-fatal (combo already taken).
/// </summary>
public sealed class HotKeyService : IDisposable
{
    public event Action? ToggleNightMode;
    public event Action? PlayPause;
    public event Action? Previous;
    public event Action? Next;
    public event Action? CycleVisualizer;
    public event Action? CycleGlow;

    private const uint ModControl = 0x0002;
    private const uint ModWin = 0x0008;
    private const uint ModNoRepeat = 0x4000;
    private const uint WmHotkey = 0x0312;
    private const uint WmUserShutdown = 0x0401; // WM_USER + 1

    private Thread? _thread;
    private IntPtr _hwnd;
    private bool _disposed;

    public void Start()
    {
        if (!OperatingSystem.IsWindows()) return;
        _thread = new Thread(MessageLoop) { IsBackground = true, Name = "LyraHotKeys" };
        _thread.Start();
    }

    private void MessageLoop()
    {
        var wndClass = new WNDCLASSEX
        {
            cbSize = (uint)Marshal.SizeOf<WNDCLASSEX>(),
            lpfnWndProc = WndProc,
            hInstance = GetModuleHandle(null),
            lpszClassName = "LyraHotKeyWindow",
        };
        if (RegisterClassEx(ref wndClass) == 0) return;
        _hwnd = CreateWindowEx(0, "LyraHotKeyWindow", "Lyra", 0, 0, 0, 0, 0,
            new IntPtr(-3), IntPtr.Zero, wndClass.hInstance, IntPtr.Zero); // HWND_MESSAGE
        if (_hwnd == IntPtr.Zero) return;

        uint mods = ModControl | ModWin | ModNoRepeat;
        TryRegister(1, mods, 0x4E); // N
        TryRegister(2, mods, 0x20); // Space
        TryRegister(3, mods, 0x25); // Left
        TryRegister(4, mods, 0x27); // Right
        TryRegister(5, mods, 0x56); // V
        TryRegister(6, mods, 0x47); // G

        while (GetMessage(out var msg, IntPtr.Zero, 0, 0) > 0)
        {
            TranslateMessage(ref msg);
            DispatchMessage(ref msg);
        }

        for (int id = 1; id <= 6; id++) UnregisterHotKey(_hwnd, id);
        DestroyWindow(_hwnd);
    }

    private void TryRegister(int id, uint mods, uint vk)
    {
        try { RegisterHotKey(_hwnd, id, mods, vk); }
        catch { /* combo taken: continue without it */ }
    }

    private IntPtr WndProc(IntPtr hwnd, uint msg, IntPtr wParam, IntPtr lParam)
    {
        if (msg == WmHotkey)
        {
            switch (wParam.ToInt32())
            {
                case 1: ToggleNightMode?.Invoke(); break;
                case 2: PlayPause?.Invoke(); break;
                case 3: Previous?.Invoke(); break;
                case 4: Next?.Invoke(); break;
                case 5: CycleVisualizer?.Invoke(); break;
                case 6: CycleGlow?.Invoke(); break;
            }
            return IntPtr.Zero;
        }
        if (msg == WmUserShutdown)
        {
            PostQuitMessage(0);
            return IntPtr.Zero;
        }
        return DefWindowProc(hwnd, msg, wParam, lParam);
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        if (_hwnd != IntPtr.Zero)
            PostMessage(_hwnd, WmUserShutdown, IntPtr.Zero, IntPtr.Zero);
        _thread?.Join(1000);
    }

    // MARK: - P/Invoke

    private delegate IntPtr WndProcDelegate(IntPtr hwnd, uint msg, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct WNDCLASSEX
    {
        public uint cbSize;
        public uint style;
        public WndProcDelegate lpfnWndProc;
        public int cbClsExtra;
        public int cbWndExtra;
        public IntPtr hInstance;
        public IntPtr hIcon;
        public IntPtr hCursor;
        public IntPtr hbrBackground;
        [MarshalAs(UnmanagedType.LPWStr)] public string? lpszMenuName;
        [MarshalAs(UnmanagedType.LPWStr)] public string lpszClassName;
        public IntPtr hIconSm;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MSG
    {
        public IntPtr hwnd;
        public uint message;
        public IntPtr wParam;
        public IntPtr lParam;
        public uint time;
        public int ptX;
        public int ptY;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern ushort RegisterClassEx(ref WNDCLASSEX lpwcx);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr CreateWindowEx(uint dwExStyle, string lpClassName, string lpWindowName,
        uint dwStyle, int x, int y, int nWidth, int nHeight, IntPtr hWndParent, IntPtr hMenu,
        IntPtr hInstance, IntPtr lpParam);

    [DllImport("user32.dll")]
    private static extern bool DestroyWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    private static extern IntPtr DefWindowProc(IntPtr hwnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern int GetMessage(out MSG lpMsg, IntPtr hwnd, uint wMsgFilterMin, uint wMsgFilterMax);

    [DllImport("user32.dll")]
    private static extern bool TranslateMessage(ref MSG lpMsg);

    [DllImport("user32.dll")]
    private static extern IntPtr DispatchMessage(ref MSG lpMsg);

    [DllImport("user32.dll")]
    private static extern void PostQuitMessage(int nExitCode);

    [DllImport("user32.dll")]
    private static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterHotKey(IntPtr hwnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnregisterHotKey(IntPtr hwnd, int id);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr GetModuleHandle(string? lpModuleName);
}
