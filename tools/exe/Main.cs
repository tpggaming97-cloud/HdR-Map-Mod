// Intrarea pentru "HdR Map.exe". Programul in sine e in "HdR Map.cmd"; tools/build_exe.ps1 le uneste.
using System;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("HdR Map")]
[assembly: AssemblyProduct("HdR Map")]
[assembly: AssemblyDescription("HdR Map")]
[assembly: AssemblyVersion("2.0.0.0")]

static class Entry
{
    [STAThread]
    static void Main()
    {
        try { MinimapMonitor2.Program.Run(); }
        catch (Exception e) { MessageBox.Show(e.Message, "HdR Map - error"); }
    }
}
