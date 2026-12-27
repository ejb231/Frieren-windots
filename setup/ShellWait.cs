// Tells start.ps1 when the Windows desktop exists. Compiled once to ShellWait.dll, because compiling at sign-in is slow.
using System; using System.Runtime.InteropServices;
public static class ShellWait {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, string t);
    public static bool Ready() { return FindWindow("Shell_TrayWnd", null) != IntPtr.Zero && FindWindow("Progman", null) != IntPtr.Zero; }
}
