@echo off
rem HdR Map - minimapul si harta pe monitorul 2: oglindeste live o zona din fereastra WoW.
rem Minimapul: oglindire de ferestre din Windows (DWM). Harta: citeste de pe ecran linia de pixeli desenata de addonul HdRMap.
rem Nu citeste memoria jocului, nu ii trimite taste sau clickuri si nu foloseste internetul.
set "MM2_SELF=%~f0"
start "HdR Map" /min powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -Command "try { $t=[IO.File]::ReadAllText($env:MM2_SELF); $m='//CS'+'START'; Add-Type -IgnoreWarnings -TypeDefinition $t.Substring($t.IndexOf($m)) -ReferencedAssemblies System.Windows.Forms,System.Drawing; [MinimapMonitor2.Program]::Run() } catch { $e=(($Error | Select-Object -First 8 | ForEach-Object { $x=$_.Exception.Message; $x.Substring(0,[Math]::Min(300,$x.Length)) }) -join [string][char]10); Add-Type -AssemblyName System.Windows.Forms; [void][Windows.Forms.MessageBox]::Show($e,'HdR Map - error') }"
exit /b

//CSSTART
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

namespace MinimapMonitor2
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X, Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct ThumbProps
    {
        public uint Flags;
        public RECT Dest;
        public RECT Source;
        public byte Opacity;
        [MarshalAs(UnmanagedType.Bool)] public bool Visible;
        [MarshalAs(UnmanagedType.Bool)] public bool ClientOnly;
    }

    public static class Native
    {
        public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
        [DllImport("dwmapi.dll")] public static extern int DwmRegisterThumbnail(IntPtr dest, IntPtr src, out IntPtr thumb);
        [DllImport("dwmapi.dll")] public static extern int DwmUnregisterThumbnail(IntPtr thumb);
        [DllImport("dwmapi.dll")] public static extern int DwmUpdateThumbnailProperties(IntPtr thumb, ref ThumbProps props);
        [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
        [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
        [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
        [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
        [DllImport("gdi32.dll")] public static extern bool BitBlt(IntPtr to, int x, int y, int w, int h, IntPtr from, int fx, int fy, uint rop);
        [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int max);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("user32.dll")] public static extern bool ReleaseCapture();
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how);
        [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
        [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
        [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int what, ref int value, int size);
    }

    public static class Program
    {
        public static void Run()
        {
            // Pixeli reali pe fiecare monitor, chiar daca au scalari diferite in Windows.
            try { Native.SetThreadDpiAwarenessContext(new IntPtr(-4)); }
            catch (EntryPointNotFoundException) { Native.SetProcessDPIAware(); }
            // Un singur program odata: a doua pornire il aduce in fata pe primul.
            bool first;
            using (System.Threading.EventWaitHandle wake = new System.Threading.EventWaitHandle(
                false, System.Threading.EventResetMode.AutoReset, "HdRMapMod.Open", out first))
            {
                if (!first) { wake.Set(); return; }
                // Fereastra neagra a PowerShell nu arata nimic, iar inchiderea ei ar opri programul.
                IntPtr console = Native.GetConsoleWindow();
                if (console != IntPtr.Zero) Native.ShowWindow(console, 0);
                Application.EnableVisualStyles();
                Application.Run(new MirrorForm(wake));
            }
        }
    }

    // Logo-ul minimal HdR Map si fontul Outfit din addon (doar literele de baza, redenumit).
    // Outfit: Copyright 2021 The Outfit Project Authors, SIL Open Font License 1.1, https://openfontlicense.org
    public static class Art
    {
        public const string LogoPng =
            "iVBORw0KGgoAAAANSUhEUgAAAQAAAAEACAYAAABccqhmAABWGElEQVR42u29eXxdV3U2/Ky99zl30ixbnqfEScEBAjFxYseJnMQZGMqsFlootH2b0pavvJQWOiJUvvdrKfRty/s2QKEUKGUyFEogk53EimcnJgkQkZI4tjxb1nylO5299/r+OOdcXQ1OHFuSJXmvXxQ7inx97zlnPXutZz1rLYKz2WbU2tpKHR0d1NXVRQDQ1NTEW7ZssQB4Wt5Ba6toGfP3r1mzhtva2nja3oOzyXmY3CWYyfemlVpaQkc7Fye/8847Eyfz+VQm8NKArBaCqwI21VJSDVikLDgJIEmEBAFJYiQswEQowSKwxAFAAREFxBhmabvZiKwwNBB4coDyNrd//3VDQJt9" +
            "offd0tIiRt7zGgYcMDgAcPai92K042wxE/3QunV31oikXkEkVpDBKhZYRoxVDF5KwEIm1BKQYEZShAaAQDTmdhNA0X9z7JujXJTBzLDMsMZYIsozOEeMHhCdZvAxAo4y4xgEdVojjuik7jywbdvARO+7paVFniuQOXMAcEk5fHt7uxnrEGvXrvVSqaZVBmaNIH65JVpD4CsBWgmgSUoFIhrlrPEXgPhX5vA3Fa9N5+B4HL8wUfiXUPx3ERGIBKLvAhz+XcZoMPgMMR0G+FkQdVhwBxH9fODMsec7OjpKYz9/c3OzdIDgAOASslbR3LxdTHTCX3fLLQukVmvA/FoIuhaMqwGsklJ5ofNFJ7K1saObEWdmqjjU42MdfIH3tyJoiF6KwWG4wKOBhImI" +
            "JBFBCBEBE4XAoLUGcIiJf0LAfmY8rkWp47H29lMTRQjt7Zvsi6QYzhwAzCafbxXN27eLsaf82rWba5NJ+RorsImINwG4WghZF4bsoaNHzj7K0YkgAAKYRx3llSd0fGtpBBbOcqNHIohxMUDFv0aiipGfjb83AhTEEUDY0e+XpBACcSoSfi4zAOApItoO4JHCkHniwIFRqQM1NzfL9k2bLNocGDgAmKUnfXt7u6787oYNd/ySUPZWC3EbA+ukoMVCSDDHzm4tM0W8HCj0ZqbY1yYMw8t+OgIa1hpYY2CsDX81GtZaIE4TYqeufF2i6HXDLyEkpJQQUkIKCSEFiASEkBAi+vkYLKI0gNmOAocyMHD8txETsSAKuQkiEb5Xa08ysF8wbWWDbbt3P/Df" +
            "ldetublZucjAAcCMv5bNzc1y7El/w823Xw0rXsfMbwR4nVKex2BYY8FsmRkmOikFACo7zxiHBBATcgiCAEFQgg5K0NHvgyCA0QG01hWAEp/eHP8z0Tk/6jGgMfF/HNITCQgpIKWCUh48z4NSHlT0q+f78DwfQkqI6P1W8hKVnyviJmwICJBEgoQUIBCCINBEtJ+I7iGJe3c+fP9PKt6waG5uFhNxJs4cAFwUa2lpkQBQmdOvb779ZcLSOyD4bcx4tVIeMVsYY8AMfXaHF+HpCsBaCx0EKJYKKBUKKJaKKBULCEolaB3AGIM4IUfExxEqTmaqZPzpJd/oynC/8lSPAaUclUSvL6WMgMGHn0jATySRSCThJ5LwPC9KAQBrw0jhBQBBSSlBJKB1wER4" +
            "klh815D97p72B595oevuzAHAdJ/2eiRMff1CbYM3MNE7ATQr5XlxOD6R05dPdyFAAIwxKJWKKORzyOdzKORzKBWLMCaAteOjgtH5/kgaMD2ffjSgVIJD5WkviCCVBz+RQDKVRiqVRjKVhu8nIKUM2cSKSGUiMAhTDgGtgwBE28nab5WE96PH2u89NTpFcFGBA4CpN9HS0kKVp86Gm26/mYHfItDrlJKNzAhLYqHTC6rI4ytZcmstglIJ+XwOueEs8rlhFIuF8GQ/Swow9lSeqY9UmZuYIAWQUiKRSCKVziCdqUYqlYbn+xBCjKpyRARmVMYkG0YGCkSA1qaHwfcR8KXdjz74SGVUsGXLFgbguAIHAJMvfY0d/9pbb230S+odLPCbgug6IQSMMbDW" +
            "msh5R530sdMbY1Ao5DGcHcTw0CAKhQKMCTAWHMay7HPiQav4XJVOLqWHZDKJTFUNMtU1SCZTYXQw6ucqIwNACCGllCHhybwPFl/2hPed9vYfdpeBYM0adhUEBwAX6PetAgDaogdpw4abLyfPu4uB9yipFkWkHDOzPZvTa61RyA8jmx3E8FAWxUIe1tryz8Th9Fxz+HMBhMrqBTNDCIFEMoWqqmpUVdcgmcpAKXVWMCAiIaQkQQStzSkAX7PEn9/b/uBzE90/Zw4AzvnEb614cK6/8Y5rBOH3AfyqUqoqKquZSCEnwiMcEYknYK1FPp9DdqAP2ewASoUCLDNEnPMTXXIOf06AwAwOT3UIIvjJJKqra1FdW49UKl2+tiGJWP4zFgCHUYGCMXqYGd8G" +
            "mbt3t2973AGBA4CXVL9vaRkJ9a/fdNsNgsWHwfxmpTyhjQZb1kSQY097gFAs5pEdHEB2oB/5/DCstRVlNOf0LxkMopNfCIFUOoPqmjpU19QikUiVxVKjowIYIlJKKWijLUDfNcb8/b6dW/c5jsABwIvq8mPHX3/TrdcKqI+A8A4hJYzWYGZTGebH6jZrLYaHBtHf24OhoUForUelAM7pJwcMYmdXSiFTVYP6hkZkqmrK9yBOqyrSAymVClM08BZr8fd7dzy4vwIIXP+BA4DR5bz1zbe9QpD4KJjfJaWSWuvywxQfMbHjl0olZAf60d/fg3xuGMyMsH7tnH6qwcAYAyJCKp1BXV0Dqmvr4fv+WCCIQVsqpWCMsWD+Dw37N/se3fZzoFw+1A4AcGkK" +
            "eOIT/7rrblmgkv5HAP49KWVKj5z4oxyfhECxUEB/7xkM9PehVCq6034GRAW+76O2vhH19fOQSCZhLcNaczYgyIHx+QLjUwd2PHBy7LPgAOASCvfXrl3rJaoaPkAsPiKVWqh1MIHjS5AgFPI59PWEjq91UI4EnNNffDCIT37leaitrUd9w3wk02nwWYHAgzG6CxZ/vWtHzeeALeZSTQvoUj311994201CiL+TSl1ntIYdQ+7FDp7P59Db3YXB/j5oo12YPwvSAyklamrr0Th/AZKpdFhZGMURwAhBSkoFbfVeNvYv9uzY+vClGA1cKgAgWltb0dbWZq9tbl6YQLINoLtIELQ2Ezp+sVhAz5ku9Pd1lx8q5/izDwjq6hvRMK8JiWRqAiBgq5SSUfnx" +
            "y4Lzf75jx46Tra2toq2tDbgEqgVzHgAqiZ6NzXe8h0GflFIu0jpgZuaROn7Y0BKUSujtOYPe3jPQQeAcf9YDgYZSHuob5qFh3gL4vh81ZXFZR0BEUMoTxpgTsObPd+3Y+pVLhSSkSyHXX3fjbas8IT4lhHx7lC9qIqg4Hoylp309Z9B95jRKpWK5rdU5/tyJCPxEAvOaFqG+vhFEAsboUfyAEFIKKWCN/UHRBB96fOdDz891bkDO1Vy/o6PDdnR08PqNt/+mkvI7Qsq1WgeReg+yHO5LieGhLI4fO4zenjNlQHA2xx50KWGMweBAH3LDQ/B8H8lUqtyfEGo8mK0xVir1cgnx7mXLV3U9cN89T1Q8U+wigFkS8m/cuHE+y8w/SCl/PW7Uidl9MEMo" +
            "haBUwpmuE+jv7RkVCTib2xFB3HFZV9+IpgWL4SUSsMZUtjebuOHIaPNNG9gP7tmztWsupgRzCQAEWgG0wW648bbbScjPSSlXBUFpQgVff18PTp88jlKpACkV4qGXzi4V7jtMCzzPx/wFi1DfOL/cmFRJEnqeL401h7W1d+179MGt0R8mzBGCUM6lkB/t4A033f4xIeUXiVAfMvwUeTdDKgUdlHDi2BGcOX0SzDZyfmeXalpgrcHgQD+K+RxS6Qx8PxFHgUREwhirhaAGSfTupcsvw9HOg+0AeK6kBDRXQv7XbNi8OOXJLyqpXlfJ8JdVfEThqX/qOHSpBKHU9E3QcTYL0gINKT00LVyMhsb5ZaVhRaWAlPLIGPNAwQ7/5oEdO07OhZRAznIdv2pv" +
            "b9fX3bB5Y8KTP1JSvjYItA4HTRKFeb2C1gFOHOvEmdMngZjkc87vrDJ/jKYzDw70o1jMI52ughf1F8TLUYyxWil5pSTv7YuXrDywa8cjh5ubm1VnZye7CGC6F2SildrQZtffdPtdguj/EJFvzEh5LwzxFLLZAZw81olisVAeLuHM2QtGA1rD8xNYuHgZauvqy6RhTBBKKSUzStrY/7lv54OfBSCi/21nH3GGWTmlh9vQZjfcePs/esr7PDP7xhhLBFXu0SeBrtMncOTQswiCknN+Zzi3acgRV6QDHO08iJMnjo6a50BE0hhjma2X8L27N9x4+z9F7LGNB4+4CABTq+Vft25djZeq+6pU3puDUjBKyiulQhCUcPJ4JwYH+hzJ5+yCph8bHaCqqhaL" +
            "l62An0jCaD2qp8D3PRVofU9xyLznwIFtA7Otl4BmG9l3XfMdKyXoO0rKteESiRFFn1IK2ewgThw7jKBYhHSnvrNJIgiV8rFk2UpU19TB6KC8d4EZ2vM8ZbR+MmD7tv07th6aTeQgzSbnX3/Tra8RUD8QUi7VWo/J9yV6u8/g5IkjEanjWnWdTW7LMQAsWLgUjfMXIBoAXQYBpZSyxhwzHLx5746HfzxbQEDOFuffsOGWm6X0fkRCLDBGGyJSYAZFwp7TJ4/j9Mljo0ZrO3M2mSBARBgc7IfWAapr6ip5AWGtMULKOiHEryxZdtljOx99+GBUIbAOAC7Q+W+4YfPbyFPfA6jKWmOIqKzlZ2tx7Ohh9PZ0uXzf2bSIh4aHsyjkc6iuroVUKi4VilBu" +
            "LtIk6F3Llq38+c5HH3l6poOAnPEn/8bb3i089Q0AylprY+eXUiIISjhy+DkMZwehlOeeTmfTBgKFfB7DQ4PIVFXD88p6AcFsLREpIWTL4uUrn9316CNPrV271jt58qR1APBSc/4bbv8t6akvWxsuhYmVfUop5PM5HDn0HIrFgiP7nF0UEAiCErKD/UhnqqJZhKFoKFpnxlKodyxdtqpz/96dP56pkYCcuYTf7XcpT33BWmOjxZoUO//wUBZHDj8HrQPXwecMF089KMotxslkuPx0RDnIYGaWSr11ydIVJ3fueOSxmQgCcmae/Lf+lvK8L5hQgiWAEefPDg7gyOGDYGud8zu76EYRDzXQ3ws/kUQ6namUD4OZWSnvTUuWrjyyc8cjMy4SmDEAsHbt" +
            "Wm/Pnj163cbN7/E8/8vhyY9yG69SHgb6+3Cs83kAIfvv9PzOZkaFQIAIGOzvhecnkMlUjQMBKdVbFi+77Lldjz48ozgBOVNO/j179uj1G295h6e8b9iw6Eojzq/Q19uN40cPhyU+Eq5339mMLBUODvTB8/2zgIB426IlK3/62L5dM6Y6IGdK2L9uwy03K+V9jxkUDekUY50/3MHnzNksBAEOFQNSircuXrpy564djzw/E0BAXGxtf3t7u77+xluu8Tz/ewD5zHaU8w/09+LEsU7n/M4wm8jBE8c6MdDfO9KEFpYIGSBfed73Nmy47dXt7e26paVFXppS4JYWiS1bzHXNd6xUoN1EWGTMiMgnJvyOdh50T5SzWWvLVlyO6pra8tLYkXZiPmFLcsOe" +
            "Pfd2xr5wKQGAAMDr1t1ZrZL8qJTiaq21GRH5KOSGs+g89Byi+r97kpxhNrYWkxBYsXI10pnq8hhyZjZKedIa8yTr7E27d+8exkWaJyAu0rx+AgCVtF9XSl0dze4rK/zyuSEc6Yyd34X+zmZvdYCtxZHDB5HPDZfL1kQktdZaKvVqqKpvALCRT9CcJwGbm5vVvffea9ZvvO3/eL7/7rill5khpERQKqLz0LOwxoSlPsf2O5sDOoGhbD+qa+qgPA8cyYaNsdrzvZctXrqy8YH77rn3YpCC8qIIfTbefpfn+5+o7OcXQsBaiyOHn0OpWHRz+5xhLpGCWmvkckOorWsoE9pECEHA89YvXLLixK4djzw+3SAgppvxX3/j7RukEv9X68BEk3zK5ZPjRw+P" +
            "CpWcOZszY8akRD43jBPHDo/itIggtdZGKfXP62+8ecN0VwZoOkm/a5ubF/icfJwELQln+IWLOaVSOHniKLq7TkIpzzm/szmrEdA6wLymRVi0eBmM1kA0dlxKKay1xwIqXvtYe/vp6Vo+IqaR9GPF/r9LJZdE5T4RD2Ds6e5Cd9cpSOf8zub8wFEP3V2n0NPdVe5iDfkAY5RSS5X1vxotHqE5wQGUSb8bb2vzfP83w7n9pGLnHxoccCo/Z5ccJzCUHUA6nUEiWe4gjEhB/4olS1bwA/f/cPt08AFyqvP+e++912y48bbbpVRfNCYw0aqukBgJSjh6+GB0ARwAOLu0dhMOD2VRU1dXnmRFBLLWWiHlLYuXXr5r146HnpvqFWRT6XViy5o1fO2tb2kk" +
            "El+KKP1R7MfJ40dQKhWj09+F/s4umWQAQgiUSkWcPH6kPGE42mFJAFgI/vK1t97auGbNGp5KPxVTGPoLtLVZVRr+rFRqiTHWAFHeLxW6u05icKDfLexwdsnyAUopDA70o7vrJKSM/YCEMdYo5S1RJXF3W1ubbW5uFrMqBagI/d/ned6fR/v6RuX9J493QgjpngRnlzwfMDyURSqdRjI1hg/wvFcuWrry8K5HH35iqlIBmoLdXQJtbXzD5s3LUJI/AaE6OuFFXAY5dPC/oYPAafydOYujAc/Dqst/qbIMbiP/yEKbV+3ate0oWlsJbW12RqcALR0dBIBNge6WStZaa8MchsM66KkTR1EqFh3r78xZRRRQKhZx6sQxROMEAUBYa1lKWWsE/TMAjnxr" +
            "5qYA8V609Rs3v8f3/Y9WlvzCwR49ONN10uX9zpxNMGU4nxuGn0ggPTJIJE4FXrZ0ycqDD9x/z1OTnQrQZEcT191yy3yp1c+IRAOzLYf+QRDg0HPPlFsiMVP2ork0ZNLDWWcXtpl41eUvg+dVpgICDNvDJX7Fnj0buoG2SWsdFpN4+hMAK0rib5Xy5llrGICIe6K7Th1HEJQuWugvhICUElLK8nuwzLDWuq9J/IoBYKLr7ezFn9GgVELXqeNhF2HEnVlrWElvPiv8LdBmJ1MlSJMa+t94201Syvaxk336+3pwtPP5aQ/9iajciVUoFFAqlSCEhOcp+L4Ppdwqsak4xbTWKJVK0FrDWkYymUAikYCUchRIODtbv4DGshWXoa6+cdwkIWv5pt2PPrBj" +
            "staQT4YH0Jo1a3jt2rs80KHPVIb3MaKdPnV8Wrf1xo6fzxeQL+RRV1uLa655NdZfvw6veMVVaGqaj0w6Dd9PgIRLASYVAKxFoVjE0NAwTp44iSef+gn27XsMzx18HgMDg6iqysD3fYQrH5xNBKBCCJw+dRzpTPWoQzMEAvuZtWvXrotSALpQBR1N3iaf237fU/4/B0Fp1Ol/4lgnerq7pu30D1c2BRgaGsIVq1fjXe9qwevuvB2XXbYS1dU1YGthRoWr7jSabGYlBmApQ465r68Pv3j2OXz/+/fgO9/5Pk6cPIGampryDAhnE0cBjfOasHjpilFRgOf5Upvg93e3P/jZyVhBTpOQQtD1199eJ3x0EIn5zCZUOkqJ3PAQDj//i2kj/aSUGBgcRH1t" +
            "LT74wT/Ab7zn19DU1IRCoYBisVg+dZz+YDpOMpTBVSmFZDIJ3/dw+PARfPZz/4Iv/utXYIxBVVUGWrto4GzRwMrLrgyrAsYABEskwWzP2BLW7N37YH90kfmilAGjkoRdvvKyv1aef3uc+8fM+oljnSiVitFor6lEzND5+/r6cNvmW/Clf/0c3vrWN8Fai6Gh4XLlQQgBIUR517v7mrovIUauNwCUSiXkcnnU1dXg9a+7A+uvvw5P/eRnOHSoE5lMxkUCEzzUbC2CoITauobyN8MowKsxbOSxI88/eKFlQXn+gr9Wcffdd/N1N22+QpD8N2uNIIJgZoqXefScOR0SbVMY+ocPnEBfXx/uuuu38S+f+z9obGxEf/9AFBUId+LPkLA2XqY5PJzDlVde" +
            "gbe+5Zfx3794Fk899RNkMhlHDmJ8VaBQyMMfs27MWstCiGuWrLz8Ww/ee09va2uraG9v52ktA3ZEij9h0aqUSnLcySAEgiBAd9epaSH+iAiDg4P4q7/8U/zD338ShUIRw8PDUEo5x5+hQKCUQn//AFKpFL721S/ive99N/r6+sqcgbPRhGB31ykEQQARtsxTtGswRda2AuCOC1AI0gWU/ez1N21+hSR5gJllXPNXSqHr1AmcPnV8yom/OOz/kz/+ED7x13+Fnp7ecgh6NrPMYGuj7WPuIZuq/J8I5XTrrPci2vCcSqXwO3f9Ab695T/R0FAPrbW7iGMIwQULl6Bp4eIyIRj1ChgLe82e9q1Pt7S0iPMpC15IGZAFi49JpbyI+S9rmnt7zkz56R86" +
            "fz9aWt6Oj/3Vn72o8xsTLhhJJhNIJhPR+4ufVvegTVKbezjVggBjDAqFIorFYjmcnSjEDX+ugM/806fReeQIDhx4AtXVVTDGcQKVUUBv7xnU1TeGY8WZ47Xjng1KfwXgV6ctAogFCBs33r6WJe2P1Urx6X/y+FF0nzk1pad/XONftXIF7rv3+8hk0mGINMFDFl0sVFdXwxiD5547iB8/8RROnTqF/v7+kIEmcuXAydCUMcP3fdTX12Hp0iVYe81rsGLFsjIZe7YQP64GPPPMs3jDL78NxWgsvOMERkcB8+YvxKIly8ZGAWws1u3d8cAT5xMFvOQIIJpQAkP2L5T0hQ4CMyK8yaO/r3tabp4xBn/1V3+KpqZ56O3tm1DVZ62FkgrpTArbtj2Cf/7s" +
            "v+CJJ55Cb28frDXhgQXn/JMJAgwGRaW/+fPn44YN1+P/+cD7ce21azEwMDhhGVZKiWx2CFdf/Ur8zw/+Af7yY3+Nhvp6JxYaM1a8v68b9Q3z4CcS5ShAKk9aW/xLAG+LfXPKIoA491+//rarhCeeYLCoPP2PH+tE7xSLfqSUGBgYwOtffwe+/rUvI5sdnHCwiLUWvu9Da40//4uP49+/9nUwM9LpdBksnOtPTUk21gAEgcbwcA6pVBL/84MfwEf+5EMoFAoxmz3hSWetxZ2vezP++xfPIpVKufLgi4iDYi4AGq/ZteuBjpcaBZwPB8Ck8CGplIo2+4i4XDHY3wsppzb3Z7aQSuG33vcboQPzxIjp+z5yuTx+432/g4cf3o7GxobyA+ZOFkybMKuu" +
            "rhbGGPz1J/4GR44cxWf+6dMoFovgCU6fINBobKzHb/zGr+PDf/JnSKfT7iKOigIEBvp70TCvCb4fRwGwSikv4OBDAP7H1OkAWltFx9138/qbX7+CmD/L1ipEdX8pJc50ncJQdnBKSzlCCORyebzyFVfhox/5MEpn7S4keJ7C7/3+B3HvvfejqakJxhiXU16sDblEqK6uws5de6C1xp133IZCoQAxJgogIhhjsWjRQvzXf92DXC7nSoNjlo1qrSGEQE1NXVkXwGGU9LLlS1d97f77fziA1laBc9QFnLMOoHn7dgGAyQQfUJ6XtgwT1/1LxSIG+nqmnPknIhSLRWy+dRPqaqsnlJAaY1BXV4u7P/cFbPnu99DU1IQgCNzTc9E7BA2amubjH//pn3HP" +
            "D+9FXW3NuEgsvr/Lly3D+uuvQy6Xd63EE1QEBvp7K6ZpgyzDKOWlrRQfAMCRr06qEIja29tNc3NzHQPvNVpzpPqDEAJ9vd1nZeEn+wL4vo91174WWptxnXzMjEQigc7OI/jCF76E2toaV1OeUTVCwPMUPvOZu89aFWAGlJK4/vprXf7/AjMD+ntHDtxwyahmYrx37ebNte3t7eZc+T1xjh1/EgAH1nuHp/z5NrwzgihU/Q30T8/pr7VGQ0M9rrhiNYql0rgQ0lqLTCaNBx7chsOdR5BMJF3YP4PMGINMJoMDP34S+x97HJlMZly9XwhCEGisefnLkUolHQicJQro7+tBEATxQh1hrbXK85q8Ir0DAEc+OzkAECGKYNDvRmO+yqREdrB/WoZ8xmPF" +
            "5s2bh/r6urOe7MYY7Ny529WRZzCbXSqVsHv3Xiglx9VhYqBfuHBBWbvhJN0TDREtIDvYP4p0Z7YQwO/GEfukAEC0qpg3bLjjBinla6OtvjJm1Pv7eqINp9NxgljU1dUilUxOWEqSUiKXy+Po0WNQDgBm8ANMeP7Q4bOq/YwxqKmpQTqddhHA2VqtidDf11P2AyKSxhgrpLz2uhs23xAtGJWTRgJayXcJIcEMG4chueEscsNDUR2ep+GDWySTybIccqLQKJfLoX9goGLTirOZtxZLoqe75wXVm56nXArwItcwlxuK/E+US4JCSJCguyaLBKQtW7aYtc1vnEfAG8O++qh0SIT+3h4gJCGmJXRkBjzPO2u6EYePhUIBwo36mrGnlxCEXD5fKWYZD+ZS" +
            "whtZn+0u3ASCK1guR+DR96QxGgT65bXNzfMiQRCdNwDERILPpTd5nldnra0o/RWQzQ6CZmSo7R6Y2cAFOLtAfYWUyA4OoFQsjJQErTWe59X5JvHLlT58XgDQ3t4eM37vjvr9y6F2drAfWgfjmHhnzpxNE5cSrdrLDgyMqsIxM5PAu0f58HkAgABgN2583ZVEYmM0VqtM/g0O9MeDCt2dcObsIqosBwf7xpCBGiDceN1Nm6+IpgeLlwwA8UpiK4J3KqU8DpV/UddfDvncsFNpOXM2A0qC+dwwCvlc2R+ZYZT0PMH0zkpffkkA0N7eblpbWwUzvd1aCwKLMuIM9J21o8uZs3M9vYwxL/jl7Ny4FGstBgb6yhE5gYUN9TpvRyvEC2kCzgIArQIAP/DI" +
            "rquI6CprDYNIxCz70OAAhHDhv7MLWIetJOrq6lBXVzvBV/h9F2GeozKQCEPZgZGqCpGwxjARvWL99tvWhDX6VnHO7cDNzdtFezsssXiD8jwZBIEmsBJSYig7iFKpACLpuumdnXc/R+eRY/j9P/jgxIdIdKp1nel2m6TPJQoQEqViAfn8MKqqamCNAYOM53sqCII3APhZ7NPnBAAjIQO/KZT+MnEUbgwNDcJaxhRP+3Y2hwHA8zz0dPfg37787y9Ysq2qyjhJ9zlqAoxhDGUHUV1dGx3LTGwtGPwmAJ88Wxqgzsb+X998+2pirI202AIIJZrD2cFp3fPnbK6mAAr19fV4seYhZ+feIDQ8NFjZOyGMMRCg127YcOflu3fffzD27RfkAGLGUBi8TinP" +
            "Z4aOxT+FfA7FYsGRf84cCTgDycBioVBZDSBmaKU8n6R+3dmqAeO+sWnTJgsAlvj2aHkmxez/UHbQsf/OnM3gasDQ0GCFPif0XQtxGwA0NTXxiwEAtbW12XXr7qwB0bp45FD84sPDWSf+ceZsBouChoeylaIgCpup+LoNGzZUT9QbIMa0/goA8FLBNUqIJrYmGvxBKJWKKBby8XoiZ86czcCZgcViHqVSqcwDWGuslHKBFelrKn0cE5GAXV1d4ZxhK272PAljrAWzkFKikMvBaA3pyjLTyu5W9lq4xGs6hpZhZIUcz745C0Zr5PPDSCaT0dAcskJIIYTdBKA99vEJASBuHCCiTXEOEf+/4eGsq/pPS4NH6PSGGcXAomQYxjLATnUxLT2kBEhB8JVA" +
            "QhEkESwzLM+eduvcUBb19Y3lKf7RgX0zgLaxzUFqzOe3GzfeOd+yebW1o8t/+fywU/9Nw2mfLxnkShbphMDyxiQum5/GkoYE0r6EdDMOptSMZeRKBsd7i3j+TA5HegrhvfAFUr6c8VFBWA4k5PPDo8qB1how49Vrm5vnHWhv767ciaMq8/8tW7YYK+wrhJA10egvQSRQKORQKhbjAYTOJtmkIBQCi1xJ46rFVXjTNfNx61UNePmiDBoyHpQSLgeYxhxAa4ve4QA/PzmMh57uxQ9+fAZPnxhC2pdIeiKMyGYwD1AqFlEqFpBIpsFsyVprpZS1ySD5CgDbK7cHqfH5P1+rVJj/M7OQklAs5GGNcfn/FDl/33CAy5tS+KPXrcTb1jahscaH0YyCthgu" +
            "WXDR1cSnu6SWSSpsvKIezS9vwAdvX47/fPw0/v7+TjzflUd9xpuxIEAU8gCFQh6pdAZac5kHKInStQC2V/IAZQCIa4QErBubbebzOZd/TsVIJwC9wwF+7fqF+NtfuQKLGpIYymv0DQUQFN5MQRU/7GwaR5gzhoyGLQAJT+B3blmGN7x6Pv7s28/i63tPoS6tRgZ0zsBAppDPjZ8jCFo3Vg8gRs3+W7vWI8LVUe1QxPX/Qj7v6v9TMLBsqGDQ+pbL8JW7Xom6jIe+bADLgBIEQeQi/hnAyShBsAz0ZQPUZzx85a5X4mNvvgxDBTMjs7JYD1DI5ytEeywin3712rVrvUo9gIj2/hEApFJ1qxi0slIApHWAoOTkv5PbvUXI5g3+v3esxl++dTUG8gFK" +
            "mqGkc/qZCthKEkqaMZAP8FdvX43/9Y7VGMyP3041c3YvFKB1MEoQxKCVKlO/stLnBQC0dHQQAGghrlJKKWY2YCYiQqlYPOv0Vmcv3ZQg9A0F+L1bl+JDb1iFvmxpJNR3hpleoiUi9A2W8EdvWInfv3Up+oYCqBl28+K5HSFxTwAzMbNRSinJck2lzwtghAAUll8eOjoxlxsM8k7/P4lDHLMFg+tX1+ITb1+N7HAA6UL9WRcNSCIMDWt84u2rcf3qWmQLZkYNx41T92IhSt3D7zIRwcKuGeXzlaQAC1oz9sWKxYK765NGzjCEAD7+1suRSUhoy47fm6X8QGAZmYRE61svh6Dw3s40K5aKE4HDmkqfFwCwZcuWaPw3fikaABISgMwolYoIowh343GB" +
            "5b7BvMGdr5yHm1/egIGcnnGho7OXlsoN5jRufnkD7nhlIwbzZsYItZhDkCoVC7CWy0QgswWBr6z0eRGrgjZv3lwLoEwAAoA1BkGpFAmAHAJc6E2RBLx342In6JlDuiER3VMxow5JBlG4Rjzc5YOICGQwsGrdnXfWRG+fRGvEBmYLdgURNUSlvrACEARlJtHZhYWMhcDgykUZrF9di3zRuNVlmBtLTnNFgw1X1OGXFqVRCMyMSeniCp4Oyv5LYQRAjSKnVwBAa2srie3bt4cTgEgsk1IJZjZhLVEgCIpuMsskkX/5wOLaVTVorPYRGHZBwBwhBAPDaKz28dqVtSgEdkaRgcYYBEEYwYfLQ9lKqQQDywBg+/btI3OXGXJZXAGIP10QBNHyT/e4XrDw" +
            "h4E1SzIu/J+jN/iqpZkw955JYSczgqBU8abIEhGIadm4gSCC7Ipx6BaUXOY/CWYZkJKwal4KbN0VnYs3eNW8FJSkGdM2HLf76SAYB0oEWj5+IhBjRSXRd7Y/7Oz8yn+eINSmPVdNmaMAX5tWURWAZ1aKMu4QZ4C4fNiLeAgoA0vjISA0Jnxwz+zkEEZKhKIMl1HNLYKXAUghIAXNGF/hCdN4pjBNCVOATZs2WdHW1mabm5sVgRbGFYCwLdiOSIDdseXM2eyrOxPB6ABhI1AkB2QGAwubm5tVW1ubFQCQz6fSDNSH7D/KU4CN0W4KhTNns5abJBhjKqYEh6VAAPVBEKTKHEAiwRkCp0cBiLVga91VdOZsNvMTE/gxgTOe52XKAKBFoZaB5Ei/P8FY" +
            "A+tKgM4uQuTqMs7JEwMxWxg7sg4g1AMgGQTJ2pEqAKtqKWWs9yWiUAbsIgBn00laGcuQkuCpsA/F2eREAGEKMFIdFFIIVlRTBgBhZF2kFrIxD2itdROAnGG6pvEKItRVeRguaHRnA2QSyl2YSZoQZGM1LwPMbAVJwOoRALDEdaO4PkJEALKrWTmbUse3DNRlPBhr8b/vPYxbPvk4rm/bhy88crQ8itvZhQye5DKZzxX+TUrUAfFQUCmSNHZBQBT+k+sDdDYFwhlmRk1SwTDj2/tO4VP3HsYTnVlUJSVK2uJT9x3G269dgKqkgjZubsKFzJ6sSAHK3yfDVWUAENb6kAphHwCXQwfn+c4mm+AzzEj7EglPYMczffjkjw5h29M9UFJgXpUHDkfTo6km" +
            "AV+JMAJwzn9h5MqoKIoYIDCTXwYAS0jICXIH5//OJsu0ZSSUQE1S4ZnjQ/jf93XiW/tPo6htWSKtLUMJQr5kcd1ltair8tA/FLiNSBfs/+M9mYlHAICZ/LEoGwkGnDm74DxfCkJ9lYeu/iL+7t7D+MIjx9CVLaEurZD01KglGxxNT9p4ZZ2LQCct5eJxuQEzRgCACImJ2ENnzi7koWMGatMe8iWDLz5yDP/wQCf+++QwalIKjRkP2jJMxXNGAEraoqnGxzUra1AIZtawzdmbetmJRtOPAIBg9mlsGYDh6D9n553nVycVBAH3PXUGf/ejw9j1XD9SnsS8Kh+GGXqCvlkShELR4PrVVVjWmES+5ABgUpIAHr3ChMIQoCIFIBfvO5scIU/KE0gmFB4/" +
            "OIBP3XcY9zxxBgDQkPHAZ3F8VPSmB4axYXUtfE9guGjcvgRMmUrQVpCAVBpN+cX1f3f1nZ1bnq8koabKw6HTeXxmaye+uvMkhooatSkv1JWcw6QMy0DKE9hwRR2sYbhd1JPUEkSji/kMhiUujegALAUTzbFz5uxcFXy92QCf+uEh/PNDR3G8t4jatEJdOtqiy+emWSlqi2WNSbxiSRUKgZ2Ra7dma0/AeLQNfV5FTcLjZ3/NVAA4B3LSPTaYHoIvpVAyjP/YdRKfvu8wfnp0CNVJicaq0PFfygptQYR8SeM1K6oxv9bHYE678t9UAUCoBKgAgCgcGPuHaMZtPQVK5VnnNOHP+H4CmaoMzKnT8Dx386eC4KtKSHhSYFtHD/7uR4fR/kwv/EjIY14k" +
            "z3+x1994ZT0EkaOfJ1MNOMFhToJGUgBCnAIwvWDYgIs9Vksgl8+jVCqNm6tPFA4/SKdTqKuthbXGrTSfZIIvGQl5ftKZxafvO4zvPd4FbRl1FUKeC0knatMK6y6rRaCtS0EnEQFG+3Lk4zaMAMJmIIHhShKQGRBCAjMIiZkZUip0d/dgeDgHKcU457bWIp1O41WvegWCwC00mbQ8H0B9lYee4QB/+s1f4LZPHsA3955CyheoSamoqYcvaOtuIbBYvSCNKxamo/n67tpPTrZMEFKOypw53Bw0ODIPwKI3XiFK8ZYAKc85554u8zyF3t5edJ3phlITT9i11uKWm5shpWsnnaxOPcuMzzzQiZv/5jF8+r5OaMuoz3iwfG7s/rnk/0Udyn9jQHE2aaNB" +
            "IYUM14VVfNuy7S8DAAketGzKOwHjcHsmnaDMDKUU+vsH0NHxcyR8f5zCSUqJoaEhbGq+EeuvX4fBwewIkDnDuXbqGRsKedK+wHf2n8Ztf3cAf/T1X6BrMMC8Kg+CMKlOytHK7RuurHPisynYSiWErEwHpLUWZLgiAghMlo21kUiImQEhJYQQM3LCyc5de85K9RtjkEgm8dGP/hGUkuWBiM5ePFzUkZCnLuNh93P9eNtnnsS7P/dTPH18GPOqPPiKoO3kNomNlf8WA5f/TyoFIASEFHG0zCHIGxMIbwQApPQHARRGHIXLEcBMItGstUilUti+/VGcOnUavu+Pe39SSgwODuKWmzfh461/gZ6eHhDRjAQzzKBOPSXDhp2DZ3K460tP443/+wlsfboX" +
            "tWmFtC9Dx+epeEAJhcDiqqUZLG9IohhY1/s/qZUzKqcA5eoeUwEyNwIAxQwNMyg/mnGXoBnmNMyMZDKJ558/jHvvexBVmarKmeejQKC/fwB/8Pt34eOtf4HBwUEUCgUopWZcanOx83wgJPiyBY3W7z6HW//2cfzbjhPwFaF2Egi+Fw1Ry/LfOvi+gHEZwKRXzsb6MQN5LwiGywCQyudzIPSEcwHBzGEEoJSacSNamRmJhI8vfvHf0NffB6XkhFGKEIShoWH82Z/+Cf71i5/F0iWLowrCMLTWiD/jZH3NNiFPWHYL8/l/eegobv6bx/G/fnAIhYDRmAkJ1ukg48ry39VO/jsVeZ2U4aEXTQNmIgEQ93ielwcA1draKtra2vSGm24/RURXxrGCEAJS" +
            "elHJYOZsB7LWIpNJ48mnfoov/Ou/4U8/8mF0dXXD89SECqi+vj60vOOtaL5pI/7j69/CAw9sw8HnDyGXyyGXy0URBF0QhUVESCaTMz6yqBTyKEn40ZNn8MkfHcLe5waQTly4kOd8RtaV5b9Lnfx3si8ugyGVByFEHClzlAKcan+0Xbe2tgq1fft2AcCC+Vj4/BLHa4U8z4tkgzOLmzXGoqamGv/4D/8Xm266Cddc82oMDA5CTcD4x+lAVVUVPvxHH8T73/8/cOrUafT19qN/oB/GmJD5PF+EVQrZwSw+/Cd/hmw2C6XUjBQfMSNs2EkqHHh+EJ++7zD+68ddICCU7k6j4zv57/StpPc8LwQDZgDERAATHwOA7du3i8pj82h5eUD0Ap7nzciiTCgK" +
            "khgeHsb/88EP4wff/zaqq6tRKBQmLPtJKaG1Rm9vL4QQWLRwIZYuWQIp5QURTswMz/PQ09MHz1MzVnVoGUgoQu9wgD/f8iy+tvsksnmN2nTYqTfdjj9e/lvn5L9TpALwvLHDvgiwdCT+L1Xxw0fHvoAa94dnVjmwqqoKTz/dgd/8rffjG1//MpLJJPL5ApSSE6YDMTiUSqWys0bIeAEAoJDNZmes83OktCtpxvu+8DS2/qQb82r9aBT3xR38OiL/rXPy3ymKAtQEhzjJEV8XFXLMI/F68BiZPc+vCB9mnhljUFdXh+2P7sC73/PbyOVyqKmpQqD1i3ZHxeSdlBJSigv4kjOaBGRmJD2B507nsPMXfVhQn4CKwmwpCCJcGonpF6g4+e+UlwAFhT7M" +
            "FaNAmcEVEYDYtGmTBQADPmyMtkQk451inu/PeCWd1hoN9fV4+JHteOvb3olnnvkF5s+bF203Nu4UoLDOfuWiNN66tgnd2QC9wxo9QwH6cwGGSwaB4TIgKEGQ0ZegqWutdvLf6SgBSniRYjbcDkzSGG2FxWEA2LRpk1VtbW2hOiitOilnegSJ+RwaKeVBKQ+lUnFGM9xaa9TX1+Opn/wMb3zTO/Dxj/053vWuX4HnechmszDGQgiKL8IlFwYyh8792fetwXtvWIznz+TR2ZPHoTMFHO0t4NRAEf3DAQZyBtqGbddSEDwZfpUjhYox84wLEwZx5fRfZ1MSAXieH/XMcHj8C0FsbTdz4ggAtLW1sYo5v/333z+44cbbDgsp5mutmYgoRpBiMQ8ihZms" +
            "09Zao7q6CrlcDh/4ww9jy3e+h9/7vd/BrbdsQjqdRrFYRLFYhDEmrolecOgbawlmeqRBhPJ2ndte0QiSEdlrGENFg/6cxqn+Io72FnDoTB6HuvM43J3H8b4iugdLGMhrFAILy2HoriTBkwKepPOqEFEk/51f7eM1K2pQdNN/Jx32mQ083w87AcM9nyyIiMGHd+/+QTY+GxQAtLS0iC1bthgm/IJIXAuQZWYhJcH3k2AewAySArwgJ6CUQl1dLXbs2o2du3bj+uvX4Y1veB02rL8Oq1atQm1NNaSSkTiisuZxfuOWPc+PwIRmPAgwgIG8HuWIQhDmVXtYVJfAtZfVhqwQA4G2yBYMuodKONFXRGd3BA5ncjjaU8DJgSLOZIMyKPBLlf8WDa5fncHy" +
            "xiQKgXHqzMm+1wz4fhKCCDokuq0gIQzoF5U+rwCgq6uLosEgPx/7YolEYtaFPsYYVFdVAQD27n0MO3bsRk1NNVauXIEVK5ZjyeLFaGioR1VV5oI4jrgcmcvlUCwWZ7wikKKwe6wFmlHSGvE2OIq4g4QirGhMYXVTGuLlESFgGbmSRa5k8GRnFu/5/E9R0i+t4Wqs/He4ZKCc/0+6TeS7BPvzSp9XANDU1MQhEWh/LqNKAMWy22SqLCXELNuLDgBVVZnytKBf/OJZPP10B4yx5UaJC1I5UTxAmVBdXTUrr1N8YhDGM36GARNYFKKZ0VwRNSQ9gc2vmodb1jTgO/u7UJc5dyLPyX+n/hAUQiCRTIXPeTgEhMJV4eEhH/u8AoAta9YwAHiWf6ZZa4oS" +
            "fmYmP5GEUgpa61kZplU2C6VSKaTT6VFh0mSmH3NzntzE6U2gGUZb/Nr6Rfjega5zvpZO/jt9szP8RDI8kIiYAKm11iz5Z5U+H4JvVAnI5/sPEfhwdJLxuBea5RaXBo0x0NqUfz8ZX5eaKUnIFQ2aX1aP1yyvwXDp3JZ4hPJfU5b/lrR1U5ynAADig5uj7j4hBAh8WA/3Ha70+Tj64paWFnngwIGACU+FuSzZOJRIxqGEI2qcYfQcgaqUwq9etyDq4yc3/XcG6D7CtvnK1J1s5NNPHjhwIGhpaSkPCCinXzEpYMGPjU0Gk6m0Q2ln40xSyOa/6ZomLGtIRGTguU//1U7+O2WpWzKVHk//gfdX+vooAIhJAcH0WJg3syAiWMtIJtPRZFGH185G5/OF" +
            "wGLl/BTe+Or5GCoYyBdw6LHy37yT/04NASgVksk0rI2jdhbWGhBwoNLXRwHAli1bQrZM42fW6kERxgzMbOEnEkgkkhOuGXbmQEAbxjuvX4hMQo5a9+3kvxdnFXgikYCfSMT+ykIIYY0ZlCx/OsrXKwEgbhzbs2drF0BPCCHBzDaudafSmQpEceZsxKlzRYNrL6vFhitqMVQw45a2TDz919lU5P/WMlLpUN8SEYBWCAkmemLnzvvPoCz1Gg8AaG5uFlEYsT10dCpr5dKZqrKazJkzjBkx5iuBd12/CJZ5Qr6oLP+t8XHNCjf9dyojsnSmusJPiSkkWx+u9PEJASDODZj5kXD/XsgDsLVIpTJQygOsSwOcjZ+/OFwwuPNV83DlgjTyJTOODIyn/75i" +
            "SSj/LQbGTf+dgjK3Uh5SqTS4PA4/yv+Zt4/N/8cBQJwbCJv7sTa2SwgpQoBneL4PP5Gc0gmxzmYv61wyFvNrfbz1tQuQK9lxZGBZ/nuFm/47tQNzk1ELcNjkK4QU1pjTZIafGJv/jwOAWA+we/fuLAH7KgVBQghkqmqcHsDZWbmAUmDRsm4BGqu88owBJ/+d3vp/uqqmYgows5ACDNq3e/fubGX9/2wAMNIYxNga8wDxi1dV1UDOUr27s6mf8JMrGly1pAq3rmnAUNGUG4+c/Hea5mQKgarqykOaOGrYfnBs/f+sANDe3m4BwErcp3VQIoICwNZaJFMp+MmUKwc6e0ES6tfWL4QUI70WTv47PeU/P5lCMpmqGAEOpXVQIiPvr/TtFwQAABYA7W1/" +
            "8DlmPhCVE8rlwExVtSsHOpvQpCAMFQyaX9aAq5dXI1fRH8AMbLzCyX+nsvyXqaoeVf6TUsKCH9+9+/6DEVVzTgCA5ubmeJ3oD4hEFEqEYUZVdQ2EIJcGOMPZ+gOq0wq/um4hijocxVaW/15e4+S/U9b+S6iqri23/4apuwCBfjDap88BANrbN0UxhP2R1oEhggRRtJwzE3YHOhXXeW5rvzT6A96ydj6aqn1owyhpi5XzUrhyYcbJf6fiubIWiUQKqVQ6DP/DSc9S68CA+EeVPn1OAAC0WQB0x803PM3MTwshCVEaoJRCdXUdLLu12+deJiNoY1HSNpRh8dzvD1g+L4U/vH05BvIaQ0WDX9+wEFVJOefkv8yhExUCA21sOFhlusN/ZlRV145spQrV" +
            "f8TMP9uzaUNHGP63vRQACEOGtrY2S8TfFUKAQTauBtTU1s3a6TcXTS9vGd1DpUuC/Y65gA/dsQL/+YdX454PvQbvv2VZ2Cw0Bz8/CULPUFCeqDz9zT8SNbV1Zfafy+2/+C7a2uzZwv8XBIAyY6jlt4zRAREkIrVRMpWOegNcNeBchTLGAgdP54FLRE5NCCOBN149H69/1bxxuoC59mEPduVg7NTtUTjbXxym5Wkk4/A/PHCkNkGg2X7rbOz/iwJAxBiK3bsf+G9r7U4pFTGziUVBNTV1ThT0kmbgA08cGYQxfMlIYInCKcQDeQ2aw5/RGMaTndmw9Dnt038ZNbX1leIfI6UC2O54bOdDv4h8/LwAYKRxgOhrsaNTRAZW19RBKc9Jg3EuGm1G2pf4" +
            "8eEsjvUWkFACl8pli7cMzU32HfCVwLGeAn58OIu0L2GnkeOwHGr/q2tqYe0IJ0dExFZ8baLmn5cEAO3t7QYApBX36CDoF0LIWBTkJ5Ooqq6BNW6m+7lEAL4SONZbwMMdvUj5L9w372x2mGFGKiHxUEcvjvUV4CsxbREAEcEai6rqmrBHx5Z7/2UQlPp1wvyg0ofPCwDi3oCdO+8/w4QfhiIDmBj+6hoaQ2GHe5jP6bTwJOHLO04gX3rhyTnOZk/JM1c0+MrOE/Dk9JLizKHCsq6+sVxWYoaRUoGBex576KGeibT/LxUARn7QiM+HYQZEnAZkMtVIlslA90C/WM98VVJh78F+fGvfKdRk1Nwmxua4BYZRk1H49t5T2HuwH1VJiemL/gnWGiTTVZEy" +
            "N17+CWGtgTXiCy9p9Pu5/tz6G29/TCl5jdbaApBKKfR0d+HEsc6RGqSzF2yYKWrG/GoPD/3pa7Gw1ke+ZOdsjjxnQ3/LSPkSJ/uL2PzJx9GdDeApmjZeh4igtcbipSvQOK8JWmsAMEopqbV+fM+OrevOVXt2ThFAVEdkYnyeokI2EcFYi5raOvh+wpUEz3EjTtITONZbxB989edghPP1HZE6u/J+TxIYjA989ec41ltEwpteUtdaC99PoKa2HmYU+SdA4M8D4Beq/Y9KY87lhzo7OxkAXbZq6cHA4reFEJl4c5DneTBaY2ho8IL27F1KXEA6IfHTY0M42l3AW9c2gUAoGXYaecz8PoekElBK4K5/68D3f3wGDRlvWtWN8Zq7xnkLUFNbF5PwVggh" +
            "rDVn0gn+veeff74U+SwmJQKIEaW9vb2fGF8KNQGwMRdQ19AIz/PALgo4twfJMBoyHr625yR+/XM/RT6wqE8raMsuGpih/I22jPq0Qj6wePfnfoqv7z6FxowHPc3SZrYWnuehrmFeOfdnhpVSEcBf2rZt20AcsU8mAKB90yYLgMjy3VoHOSFQLgkmEknU1DWMqkU6e/E8siHj4fs/7sIdnzqAhzp6UZ/xkEmEZFIMBvHGXmfTV7JlHnF6y0AmIVGf8fBQRy/u+NQBfP/HXWiomn7nj9Pu2roGJBKJitIfpNZ6uMR0NwCKfBWTlgJEogBuaWmR99//w/5lyy9brZT/GmOsobBfGL7vY2CgzxGBLzEdyPgSJ/qL+Pa+U3j2VA6L6hJY0ZhEJqXgCTFq" +
            "e7G7slMvXxYAlCKkPIl0UkIScODwID723efQ+p8HcSYboPYi7jSQUmLRkuUQUbrNDKOUJ601/75vx4Nfa2lpkR13333OAKDO5zpZ4n8wRv8GURhBxP0BNbX16O054yoCLzGvTPsSDMbXdp/E9w90YcMVddh8VSPWrqrBynkp1KQUPEmTLyFm5/FjATkwjL5sgMPdeRw4NIitT/dg97P9GC4a1KZV2Nl5EZw/Zv4bGucjmUqXt3UTQRijDRP/4/nU4l/yH2htbRVtbW12/Y23fVd53tt0EBgikkQCxWIBhw8+45z/AmSzxjKGiwaBYWQSEvOrPcyr9pH0BKQguEs7hZp+yygEFt3ZEs5kAwwXDTxJyCRk+d5c7Mk/Ky9/WXlLFzMb5XlSl4Lv7tm5" +
            "9R0tLS1yy5YtL2lV9UuOADo6OqKag/1/rTFvpijpt9YglUqhtr4RPWdOuyjgPHkBAKhJqbCDkBndQwFODZQcOYjpm26sJMFXhJTnwUa9HBfT+ePTv3H+AqRSqYrTn8gaY4RHn5ikIOjcLEaa9Rtv+47yvbePRAGEoFTC8wefAVvj1IGTdDLR+d8qZ+eRF/EMG9rCYEghseryl5Vn/senvwn0d3bveLDlfE7/8+UARuYgMH3CGvOWkSjAIpFMoqFhHrpOn4BSnosCJoEoZJewX9IDP402mDdvARLJ5LjT37D4xIWcDue1n2HLli2mpaVF7Nr14FPW2m8p5QlmNrEuoGHeAiRGOpScOXOG81f9JRIJNMxbUFH3Z6OUJ6yx39y38/6ftLS0iPM5/c8b" +
            "AABgzZo1DIDI6I8Zo/NRFMA2EirMa1rkdAHOnF3wuG+LeU2L4Hlexbx/IqODnIT9GACKfPG87Ly1u+2RLuCBB37Us2T5ZfWe598Q6wKYGalUGrnhIZSKRZBwi6CcOXup5I81BlVV1Vi4eFml6s94nie1Nv+0e+e2b7e0tMi7X0Ldf1JIwDERBK9tbm5McOLnRNQQERRCSonhoSw6Dz3rogBnznB+Az9XXHYFMplqWGMAKg/m7Qk88/LHHnqo92wLP6Y8BYhTlJaWFnGgvb2bmT8upRLMzHHDQlV1DerqG2Hc1CBnzl5yw09dfSOqqmpgQucHM7OUSjD449HAD3Ehzj9ZtSVqbW2l7du3i8Am9kslX6O1LpcFtdY4dPAZ6CBwIODM2Tme/MrzsOry" +
            "l5X1NCHxp6TR+glPlNY1NTVxtOqbLzSEv+D329HRQe3t7dqy+FDl2wn7ln00LVjsCEFnzl4C8de0YDE83x9VSYualD7U3t6uJ0vMPSkN/B0dHdzS0iIfvP8HhxYvW7na9xKvNsaMEILpDIqFPPL5nJsZ4MzZiyj+amvrsWDRElgzUvbzPF9qHXx1785t/3i+op+pSgEqoolWXHfLjvnSqJ8SRGO0RlwQCQSlIp4/+Ez0odzNduZsItGXlAKrVr8MnpdA5D+WSADM3Tawr9yzZ0M30IYLzf0nMwWoIAQ7aN/DD5+2bP5YSimYwzdprUEimcSChUtgrSMEnTmbOPQ3aFq4JBLRlYdvWymFsNb88Z49W7taWjpospx/0lKAcanAfT98cvHSldd7nndl" +
            "ZSqQTlehWCwgnxt2qYAzZ2NC/7r6BixYuLRcNQtDf08FQXD/np3bPjKZof9URAAAgC2RQhDae7/RZkAIUUYsZotFi5fBT7ghos6cjSLLEwksXLQMzOUU2QohSGvTL2zidwHQlgtQ/E0bAKCtzba0tIg9e+7tBNsPhtqAOBWwUL6PRYuXuyYhZ84qyn6LliyHqmD9ozl/gq35w127fnikpaVFoK1t0k/NKYnDOzo6uLm5We149OEnFi9d+SrP868yxmoiEtZapNJpWLYYyg64VMDZJS740Zi/YBEa5zXBRJ1+zNCe5ykdBN/Zs3PrXzY3N6t7773XTMNQpEmOLlpbsfGhfY0s+AkStNhaw0A4Q5BI4MihZ0MQcMNDnF2Sbb4aVTW1WL5ydcXzz1YI" +
            "Sdba4x75r9m0aW1vW9vksf5TnwJUVgU6OmjnzvvPWGveG4224MoRl4uXroBXXiriKgPOLp1hhNZaeH4Ci5euGDOlkRgAsbXva2//YXc0gWvKCLMpjb/jVGDnjkcOLl66Unq+vynsGIQI5Y4+kqkUBvp7nTbA2SVny1ZcjmQqParTz/d9pXXw13t2bvvSVIb+0wIAQLhVKFQJ/vCRJctW3eh56vK4NBhPE5ZSYnCgrzzq2Jmzudzma4zBoiXLUVffMK7kp4PgoT07tv52S0uLvPfee+00D0aeQj4A4OtuuaVJavW4EGKpMcYSkQAzpFI4cewIerpPuTFizuZ4vT9A4/yFWLxkOYzWcZeflVIKy3zUFIJr9+17uOtC23xnAgcwrm1438MPn7aW3wkg" +
            "IIr4gAgRFy5eipra+vLMM2fO5qLYp6a2AQsXLy23+EYTfhhAwLb0zn37Hj49GW2+MyYFGMsH7NrxcOeipSu7fc//5ZgPCHGAUF1Th+GhLIJSCcJNEXI2x/r7U+kMlq+8fNQBF034UYEOPrB3x8Pfm468/6IAQMQH2BAEHtm/aOmqJt/3rov1AcwMISWqqmuQHeiHMcaBgLM5097r+T5WrFoNpbxK0k97vqeCUun/7t257RPNzc2qotV37gHAKFLwvnt+tHjpqms9z/ulMghEA0XTVdUY7O+NLpQDAWezt9zHbCGExPJVq5FMpsrNcGWxjw5+tGfH1vdMF+l3sUjAiWcJrt1ck6iSO6QQr4ynCDEzpFQYHhrEkcPPgRmuROgMs7W9lwhYvnI1MlU1" +
            "MEZXjPVW0hjzE10QN+7ff392uki/i0UCYsJZgge2DWhr32ysOSmllPFuAWM0qqprsHTZKrcQw9ms3jK0dPkqVFWPdn4ppTTWnNTMb9m///7B6ST9ZgoAxMtF5P4dWw8xmzcw86AQQjCzLTOmdfVYsmyl6xx0Nvtc31osWbZyVGWLma0QUjBjgNm8Yf+OrYemosV3NqQAZYuJj/UbN98qlbrPWiuj2ClUCyqFvt5uHD962JGCzjBb2nuXLFuJ+oZ5I2VtZgsSEIJMyZg79+/Y+vDFIP1wsUlAnKUysHPHIweXLF31jJSyhUcYVLLWIpOpguf7yA72OY2As9nn/JHeRQhBJW3euX/n1h/NBOefEQAQg8DatWu9/ft2/nTR0lUHlVRv50gOWAkCiUQK" +
            "2YH+kBdw0YAzzBy2P+7rX7p81XjnB1gIKbSx79m3c+u31q5d6+3Zs0fPhHc+Y8T3J0+ejDQCDz+5ZMmKo8rz3sLhVESKQSCdziCZSmNwoA/M7FICZzNC289sQSAsXb4KdfWN45xfSimMDn5r786tX21ublYzxflnFACMSQcOLFl62Uml1JuYLUdKQbLWIpVKI5WpcmIhZzNC5MPGQkiBZSsvHyNlZwaIpZRCB6Xf3bPzoX+dKWH/jAWA0SDw8GNLlqw6KpV8S7gYZQQEkskUMlVVGMoOQGvtQMDZRZP3ep6P5StXo6qqppLtZyIBIcKTf6Y6/4wEgDEgcCDkBMTbiIiiEiGFG4cSqK6tQ354CMVi0Y0Wczbt03yS6TSWr7wCyVSqsq3XCiGEEARt" +
            "9bv37tj27zMp558VADC6b+DhJ5cuW/EzIvFmIuEx2/IsAaUUausaEBSLyOdzLhJwNm0tvdU1dVi+8gp4njeqp1+EQy1KWptf3bdz27dnWs4/awBgVCTw6CNPL1uyYhcp8WYhZNpaW941IIRAbX0DLFvkhrIgBwLOptCMMWhoXICly1eVG31GFH5KErgvCPhN+3dvvW+mhv2zBgBGgcDO7c8vWbZiKwnxBilVnbVhAxGi8ktNbR2k8jCUHQAAFw04m1yyLxpSs3DxMixctKSsTo0be5TyFDMftSX9un17tu2ZDc4/KwBgVDrw6Pbji5Zd9n0B3KSUtyTsIgzlzNZaVFVVI5XKYHg4Cx0EbsSYs0kb3e15HpYuv2xsjb/c1Wet/bEu5F+3d+8jz8wW" +
            "5581ABCDQEtLi9x63z29TfPqvim85FW+5708AoGyViCZSqOmth6lkuMFnE1GyK9RVR2O7k5lMuXZ/VHgaTzfU8YE/xXk+96yf//u01Fbr5ktn29WHZEdHR3c2toqvvGNbxSOdh785tJlKxuU56+31kallxAEpJSorW+EIMLwcNalBM7OK+RnZsxvWoQly1ZCSAlbwfQTkfA8T+gg+Kfdjz74vuPHjxdbW1vF3XffbWefhnF2ai8JgL3+xs3vl0J9hgheNG24DGpSKmQH+3HieCdKxSKUW0Di7FxDfj/c1VdbVx/O70N5jZeJWtdLxto/3Ltj6+db0Sra0MazsXd9VifJIS/wyP5lKy7fTqBblVL1o3kBg1QyTAl0UEIhl0PUlOGedGfjHB/MMMag" +
            "tq4ey1ZchnSmqjLkj/J9X1nLh4yxb9m7c+v3mpub1Vc6v2Jn6+CKWQ0AI2XChw4vXrR8C5NY43nqSmstj0sJ6hrhJxLIDQ/D6ADkCEJnY059oVTE8i+FEGJsyA/P86QxwQMFm3vTYzsf6ZhNZN9cSwFGWeVQhQ033d4qhPh4SOBYTQQ1khJIFItFdJ06hv6+XgghIIRwacElPrDTWouamjosWLwUyWRqTMgPLaVQYGbL/PHdjz7412OfOQcAM8MEA0wAr79x8x1CqM9KKVcFQclEegGKhUMkBAb6enD65HGUSgVIqcLhbQ4ILqH23TDc93wfTQsWo75hHpi5LOwJ0322nudLY/Uho3HX3p0PbKvkn+aE08yhu2oJ4ObmZrVnx7YHyAxdZ7T+D8/z" +
            "ZNRHYGJ212qN2vpGrFr9MjTOWxB+Lwr3nF0Kp76BtRb1jfNw2eqXo6FxPqJKUlnVR0TkeZ7URn/dFu31e3c+sK25uVlFub6dW5MM5piNSgluvO19JOSnhRSNOgjGRQNCCAwNZXHm1AkMDw2CXFow58P9TFU15i9YjKrqGnD0PYpaeJlhledLY/QZy/zHex998KtzKeTHXCIB8QJ6AQDU0tIiH7jvnicWr7z828S8TEp1FQjElssyYmstEokkausb4PkJFAt5BEEJ5KoFc4fdjzT8vp/AwsVLsXDxMiQSSRijK+v+RkgppFSCrfmeLuAd+3Y/2N7S0iI7OjrQ0dFh5+4sozlslUzt+uY73iNBfyukXKx1EFcKRBjVEaSUCIIAfb1n0NtzBkGpBCnl" +
            "KC24s9kl5jHGQHke6hvmoXHegnL3XkW4b4mIlPLIWH2MNf3Z7p33f23sszNXbc7Xwjo7Oy0A0draSl/7yr8+tWDlkq8TixpB4rVSSrJhNEAAyNpwi0t1dQ1qaupBglAs5MtDRxxHMLtOfCklGhrnY9GSFairbwCIylxPSAuxVUpJIiLL/EWdD965d8/WPa2traK9vZ06OzvNpTHN8BKxyjxu/Y233SSE+Dup1HVGa4RAADmWHyjk8+jpPo3Bgb4yEDiOYIae+NbCRHMiamrr0ThvAZKpVDn3r9TwC0FKSgVjgj3Q9Oe7dj2wfS7n+g4AKj5zS0uL2LJli1m7dq2XqGr4AEF8VEq1QOsgZoBl/KTEZcNiPo++vm4M9PUgCAIHBDOQ3PM8D7V1Dahr" +
            "mI9kKgW2XN7FF8t4iUgq5cEY08WwH9/d/uDno01VcsuWLfZSW0V1yca0lUh/bXPzQo+TH4XA+5WQSa31hEAghECxWER/bzf6+3tQKhbLZKHjCaY/v49Ld76fQF19I+oaGpFIJMee+PG9FEop0toUQPx5BPbvdu/edqLyQLh0B5pfws9Sc3OzjIme6zbe+SpP8kcZeKeUUmitOSKJxgFBEATIDvajv7cH+dwQLLMjDKeR2CMipNIZ1NU3oqamDp7vn9XxpVJkjQEY37Rk/9ee9q0/uxTDfQcA55AWAMD1N96+Tgr6CEBvF1LAjEQEZQ0BCQEpBKy1GB7Kor+vG0PZwfKwCBcVTM1pr5RCpqoW9Q2NyFRVh5r9cTl+2K4bO75l/i+2/Km9O7fuqnB8" +
            "6zbPOgAYY62ipaWDRvoK7riRwR8mwpuUVBSmBhhFFo7oBQjFYh7ZwQEMDvShkM8hrCqImHV2YHAe/fjWGgghy4NeqmtqkUikAPAo9V5M7hFBKaVgjIEF/5eA+PSu9vt3AkBra6toawOANrdt1gHAC+FAq2gF0NYWPigbmje/llj8AYh+RUqVNkbDWmuirUUiPkjCWfBhF1k+n8PgQB+y2QGUisUofSAQucjghZ3ewtrQqROJJKqqa1BTW49UKgMhReT0tvz4RtujWAghQ1Zf58H8HZC4e1f7/Xtjx0fF/XTmAOAccWD0g7Nx461XslDvB+HXpZRNNuwhKIecY6OCeIR0LjeMoewghoeyKBXz5Qe8UltwqQFC5eeOT3IhCIlECpmqalRV1yCVzkAp" +
            "b9TPjA3zhZQkiKCNPiNAX4UR/7Jz532/iCO61lbn+A4AJiEiaOkYSQ3Wr7+tCUq0kOD3ChLXCiHCkDOMCjAeDCSIAKM18oUchgYHMTycRalYCPkFYFR0MBcBofJzlU95AFIp+InkiNOn0pBSgTkc6DLW6RGOd5NSyhAULD/OxF81MvHtfQ/fczrO8desWcPO8R0ATLaJlpYWqmSO19942y0g+k0CvU4p2Riz1MzQAAsiEmAOxcYVp761FqViEfn8MIaHssjnhxEUizAV46YFERDxB1Fv+izgrQjR2y3n8fEXopkMnp9AOp1BOlOFVCoDP5EoayrKJ3158SZbgCwRVFxl0dr0AHyvEOIrO7ff/xBGl3bnVLeeA4BZUD4EgObm1y8MrHkjiN/JTM2e" +
            "p1TITpfBIOYLiBkRMSggBIERRgelYgGFfA75Qg7FfB6lUhGRJqEMClQBCJXS5OkFhxEnr4xWxjq7IIJUHnzfRyKVRiqZRjKdhu8nIJUKm+ojhw9PekSBE1uAmAhKCBmXXTUR2sH0TU/IH7a333tqTL+Hcay+AwBcDEERAFRGBes23rlGCfsOgN4G4OpwGKmtjAyoMk3AmOgAkWMEQYBSsYBisRD9WkQQhKBgo4aW8k2k2ClpfM8C0Uu+0TyCKmMcncNvx1FN9PpCSCil4Hk+/IQPP5FEMpmGn0jC87xyZ2XlKV8BYqOcPjzpBbQOANBTRPiuZvOdfY9u+/kLXXdnDgBmQlRQeRLRhubXXw02r2fmNwK41vM8xeDYgS0z7NkAYeyJby3DWo0gCBCU" +
            "SgiCEnQQlH/VOoA2GmzDPHvkNOb4n4ncfNRjQKN+U/EehIhOdAWlPCjlwfN9KOXD8+Lfe6EYSgjQWVKACRxeEgkSUoBA0UlP+4nwQ4a9b3f71qcq3+gE19iZA4CZpydobt4uxraSbthwxy+R5NtA2MzAOiHEIiFkRIpZsLWWQSEgxN7HTDyGSIvJwpFcG4hBJU47rIl+tSYmKMNTmxmMyCG54nXHAI4QInJmGakfJWSkggw3Lo35+6PXRaWzhy8eLXcHhw7PgkiIMNoR4fuzfIKA/cTYxgbbdu9+4L8xrqV7k3X1ewcAs+76tra20vbt28XYU2vt5s21iZK4hog2WWtvJqJXCSlrBYmyyCUKlQ0QYwBTOPKcqLJKEIfho0GCRv4vne1G05hIYGwK" +
            "EP6rMh3gMb+OcvQwPbCj3y/JWD4NxI07ZgDAk8y0XVhsLxTMEwcObBsYG01t2rTJtrXNznn7DgCcnTUyaGpq4rG567XNzQuV8a4iIdcysI6Aq8G8UiqlonFVo/Ln0cAQOlucOVR4MfFkPCA04oBR6s9j/24ikqN5jFDYo7XWRHgewE9AvB9MjxulO/Y9/PDpsVxKV1cXuZPeAcAl1X8QPvTjc9o1a1r82vkDlwkWL2fYNQBfxUxXALySiOZJqSpOeY7CcDv2hLY8SlBwrnjANJJ1UAQsVMFNiDLhWNbgGg0GnyGmwwA/CxJPM3EHCfp5cbD7+QMHDgQTcSYRGFp3yjsAcIAQAcJEEUJsVzc311XpxAqWdgWsWMGEpSBeAcYSAhYyaD7ASSJKhAKk" +
            "OAWgcXc9/h7Hvld5psfEYcxPMAogzgN0BsynCXQM4CMWdEwSd5KVnfmk7jywbVQoP+6Edw7vAMDZOd+bVmpp6aBzdZy1a9d6ntdYTSlVbQNbC9Y1SoqUAdUTuIqZPcHkQ7DHTL4AexZgEihaSwGBAzAFRFwi4kFrMSAkhqFlVggeZPaGpBzKvsicvDFAtoYBl8c7AHA26cRi/I0KR7PT2TXZ1dVF8d8fSW+do88y+/8BJ3azuOqiSw4AAAAASUVORK5CYII=";
        public const string TextFont =
            "AAEAAAALAIAAAwAwT1MvMnJWc3sAAAE4AAAAYGNtYXAIWQdOAAADHAAAAKZnYXNwAAAAEAAAI3gAAAAIZ2x5ZrcRrEwAAASIAAAc9mhlYWQuhP2OAAAAvAAAADZoaGVhBx8CQgAAAPQAAAAkaG10eMRyEf8AAAGYAAABhGxvY2FohG9fAAADxAAAAMRtYXhwAGkAVQAAARgAAAAgbmFtZVbuYyQAACGAAAAB13Bvc3T/nwAyAAAjWAAAACAAAQAAAAEZmmeRhaJfDzz1CAMD6AAAAADc2+X+AAAAAOddusr/gP8vA7QDGgAAAAYAAgAAAAAAAAABAAAD6P78AAAD1f+A/w8DtAABAAAAAAAAAAAAAAAAAAAAYQABAAAAYQBPAAUABAABAAEAAAAA" +
            "AAAAAAAAAAAAAQABAAQCOAGQAAUAAAKKAlgAAABLAooCWAAAAV4AMgEdAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAAGZyYWcAQAAgAH4D6P78AAAD6AEEAAAAAQAAAAAB2wK2AAAAIAAJAq4AUQK4AB8CbwBSArAALwLkAFICTgBSAjYAUgMFAC8CwgBSAQIAUgHvAB4CmgBSAigAUgNHAFICxgBSAxoALwJeAFIDMQAvAnYAUgIrACACcQAeAqsASgKwAB8D1QAgArMAHgKZAB0CRwAnAkYAJAJGAEIB6QAjAkYAJAIYACMBjwARAkMAIwIkAEIA4AA3AOb/gAHyAEIA3gBCA1cAQgIkAEICNgAjAkYAQgJHACQBowBCAasAGAFwABYCBAA2" +
            "Af8ACwLuAA4B+AARAgIAEAG/ABwCkAAvAVsAHwIdACECGgAeAlYAIQIdABwCNAAoAg0AHwImACsCNAAnANAAAAEiAFABEwBHAQ8ARgENAEIBBQA/AfkAKAHqADECgAAwAYYADgGGAA4BzQBCAfkAFAEvAC4BLgAeAUMAHgFDACQBUgBPAVIAJAGQAEUA7QBFAu4ANQKTADoBFgBiAkwAOQIeADsCHgA7Ah4AOwIeADsCHgA2AcUANQKUADIAAAAoARkAKAAAAAIAAAADAAAAFAADAAEAAAAUAAQAkgAAABAAEAADAAAALwA5AEAAWgBgAHoAfv//AAAAIAAwADoAQQBbAGEAe///AAAABQAA/8AAAP+6AAAAAQAQAAAALAAAADYAAAA+AAAAPwBE" +
            "AFIARwBXAF4AVQBTAEwATQBGAFgAQQBKAEAASABCAEMAWwBZAFoARQBUAFAASQBRAF0ASwBgAE4AVgBPAFwAAAAAACMAPQB3AKoA1AD0AQ4BRgFgAWwBiwGmAbgB1wH2Ai4CWAKaAskDBgMaAz4DUwNzA5gDtQPUBBAETgR9BLsE9AUYBWYFjAWoBdYF7wX7BjkGXwaRBtAHDQctB2kHfAefB7IH0QfyCA0ILAheCHAIoAjfCPsJOwl2CYwJ5gogCiAKNgpWCnwKrArJCwULIwtGC1ULZAtwC3wLmQu2C/EMLAxEDFwMbwx8DOoNMw1ADYMNlg2pDbwN0A34DgwOZQ5zDnsABABRAAACWwK2AAMABwALAA8AAHMRIRElIREhFzcXBxMXBydRAgr+" +
            "VAFO/rIkKd4pBSnoKQK2/UpeAfqiKd4pAQ0q6SoAAAIAHwAAApoCtgAHAAsAAHMBMwEjAzMDNzUhFR8BHEQBG2bpI+sjAW0Ctv1KAkv9tZ1SUgACAFIAAAJCArYAJAAoAABzNTMyNjU0JiYjIzUzMjY1NCYjIzUzMhYWFRQGBzcWFhUUBgYjIREzEZHSPEQeOSbVxzI7PjPDxURbLz07CENLNmVJ/vReUkcyIjcgUjUyMjVSMVAwOFQYHhhhQjdYNQK2/UoAAAEAL//2Ao8CwAAhAABFIi4CNTQ+AjMyFhcHJiYjIg4CFRQeAjMyNjcXBgYBjUuAXzQ0X39LUnwwQSFfPTdcRCUlRFw3QWAhQTCBCjdigkpLgmE3ODBBJSonSGI6OmJIJyslQDI4" +
            "AAIAUgAAArQCtgAXABsAAHM1MzI2NjU0JiYjIzUzMh4CFRQOAiMhETMRkMFNdEFCdEzAwkyBXzU1XoFL/v1eVkN2TUx2QlY0Xn5LSn9eNAK2/UoAAAQAUgAAAiACtgADAAcACwAPAABzETMRIzUhFQE1IRUBNSEVUl4eAY7+cgFt/pMBiQK2/UpWVgE6UlIBJlZWAAADAFIAAAINArYAAwAHAAsAAHMRMxEDNSEVATUhFVJeHgFq/pYBewK2/UoBMVZWAS9WVgAAAQAv//YC2QLAACUAAEUiLgI1ND4CMzIWFwcmJiMiBgYVFBYWMzI2NjUXITUhFRQGBgGMSX9fNjZggUxTjC9BIWxATHVBQnBISWs6Of7UAVRVlwo3YoJLS4FiNkA8QTAzRHhO" +
            "T3hEOG1PKVYOeaNSAAMAUgAAAnACtgADAAcACwAAcxEzESERMxEBNSEVUl4BYl7+IgGXArb9SgK2/UoBPFZWAAABAFIAAACwArYAAwAAcxEzEVJeArb9SgABAB7/9gGlArYAEQAAVyImJzcWFjMyNjY1ETMRFAYG0jxbHUITOSMjNh9eN18KLyg9HB4eOysB4v4jRWY4AAIAUgAAAnwCtgAGAAoAAGEBATMBNQEhETMRAf/+ogFXev6OAXz91l4BagFM/pw0/noCtv1KAAIAUgAAAgYCtgADAAcAAHMRMxEjNSEVUl4eAXQCtv1KVlYAAAEAUgAAAvUCtgAPAABzETMBIwEzESMRFwMjAzcRUkIBJi0BJkJeFuhC6BUCtv4dAeP9SgIRBv6DAX0G" +
            "/e8AAwBSAAACdAK2AAQACAANAABzETMXESEBNwEHJxEzEVJCHAGC/lYMAasNHF4Ctm39twI5ff3IfmcCT/1KAAACAC//9gLrAsAAEwAlAABFIi4CNTQ+AjMyHgIVFA4CJzI2NjU0LgIjIgYGFRQeAgGOSoBgNTVff0pKf2A2Nl9/S0txQiZEXDhKcUElQ10KN2OCSkuBYjY2YoJLSoJiN1pFeU46YUgnRHhOOmNHKAAAAgBSAAACNAK2ABUAGQAAUzUzMjY2NTQmJiMjNTMyFhYVFAYGIwERMxGRvSc9IyM9J73DQGU7O2VA/v5eAQ5SIDooKDogUjRfQUBfNf7yArb9SgAAAwAv/88DFwLAABMAFwApAABFIi4CNTQ+AjMyHgIVFA4CBQE3ASUy" +
            "NjY1NC4CIyIGBhUUHgIBj0qAYDY2X39KSn9gNTVffwED/rs9AUT+dkpyQSVEXDhKckEmQ10KN2OCSkuBYjY2YoJLSoJiNycBRT3+u0RFeU46YUgnRHhOOmNHKAAAAwBSAAACWQK2ABMAFwAbAABTNTMyNjU0JiMjNTMyFhYVFAYGIwMRMxEhAzcBkbw9QkE9vcBCYjU1YkL/XgEy/FkBGgEuTz41MkJSM1g5O1gx/tICtv1KATcf/qoAAAEAIP/2Af4CwAAqAABFIiYnNxYWMzI2NTQuBTU0NjYzMhYXByYmIyIGFRQeBRUUBgETUnQtQCFWPz5LJD1ISDwlOWM+RGwiQB9HLjhCJTxJSDwlfwo8OUAuLzYvJzAfGR0rRjU7Uy01K0AkJDEsIyse" +
            "GR4uSTdcaAAAAgAeAAACUwK2AAMABwAAYREzEQE1IRUBCl7+tgI1AqL9XgJgVlYAAAEASv/2AmICtgAVAABFIiYmNREzERQWFjMyNjY1ETMRFAYGAVZNeUZeLk8xM00tX0Z4CkV5TQG1/k03UCwsUDYBtP5KTXhFAAEAHwAAApECtgAHAABhATMTIxMzAQE1/upm5SXnZf7oArb9tQJL/UoAAAEAIAAAA7QCtgAPAABhAzMTIxMzEyMTMwMjAzMDAQPjXrQbsUSxGrRd4kOyGrECtv3KAjb9ygI2/UoCNf3LAAADAB4AAAKVArYABwALAA8AAGEDIwEzEzMBIQEXAwEnEzMCJ9oR/u5w2BEBEv2JAQ1A4wEBP9ZqAT4BeP7V/nUBcTj+xwFPOAEv" +
            "AAIAHQAAAn0CtgAHAAsAAEEBMxMjEzMBAxEzEQEu/u9t3DHda/7tTF4BGgGc/q8BUf5k/uYBWP6oAAADACcAAAIdArYAAwAIAA0AAHcBMwEHNTchFQE1IRUHJwGIbv54blABn/4mAeFRQQI1/ctBQRVWAmBWQBYAAAMAJP/2AgUB5QAQAB8AJgAARSImJjU0NjYzMhYWFxUOAicyNjU0JiYjIgYGFRQWFhc1Nyc1MxEBDEFqPT1pQjZVNAMDM1UoQ1IlRC0tRScnRrwREVsKQXBGRnBCLU80jzNQLVVbRzFJKSpJLzBJKkuAdHN0/iUAAAMAQv/2AiICygAQABcAJwAARSImJic1PgIzMhYWFRQGBiURMxEHFxU3MjY2NTQmJiMiBgYVFBYWATw2" +
            "VzQDAzVXNUFpPDxp/sVaERGRLUQoKEQsLUQmJUUKLVAzjzRPLUJwRkZwQQoCyv6dc3SASypJMC9KKSlKMC9JKgABACP/9gHSAeUAHQAARSImJjU0NjYzMhYXByYmIyIGBhUUFhYzMjY3FwYGARtGcUFBcUY3XiI8Fj8mLUYoKEYtJj8XOyFfCkJxRUZwQSknPBobKUgvL0gqGxo8JioAAwAk//YCBQLKABAAIAAnAABFIiYmNTQ2NjMyFhYXFQ4CJzI2NjU0JiYjIgYGFRQWFgUjNTcnETMBC0JoPT1oQjVWNQMDNFYnLUMmJ0MtLUQnJ0UBGFsREVsKQXBGRnBCLU80jzNQLVUqSS8xSCoqSS8wSSpLgHRzAWMAAAEAI//2AfgB5QAlAABFIiYm" +
            "NTQ2NjMyFhYVFAYHITUhBzQmJiMiBgYVFBYWMzI2NxcGBgEeR3JCQW9FQmU5AgP+bwFhISI+LC5GJihKMChDGDoiYwpBcEdGcEE8akMKFw9LHTBDJShIMTJLKRwcOygqAAIAEQAAAbkC1AAQABQAAHMRNDY2MzIWFwcmJiMiBhURAzUhFYYuUTYpPBk7DSAXKy/PAWYCIjVPLhwbOg4PMiz93gGJUlIAAAMAI/8vAgEB5QATACQANAAARSImJzcWFjMyNjU1Nyc1MxEUBgYnIiYmNTQ2NjMyFhYXFQ4CJzI2NjU0JiYjIgYGFRQWFgEHSXEiOh1QN0lVEBBaP3FKQWc8PGdBOFYzAgMzViUsQyQlQi0tRCcnRdE2MTslJ01Bdmtqff44RGY62T5t" +
            "RERrPyxPNX40TyxVJkUuLkUnJ0UtLUYnAAIAQgAAAewCygASABYAAGERNCYjIgYGFSc0NjYzMhYWFREhETMRAZJENiQ4ICUwVjY2UzD+VloBFTZGIDgkFTZUMTBWOP7ZAsr9NgACADcAAACpAq0AAwAPAABzETMRAyImNTQ2MzIWFRQGQ1otGSAgGRkgIAHb/iUCOiEZGCEhGBkhAAL/gP8vALECrQAQABwAAFciJic3FhYzMjY1ETMRFAYGEyImNTQ2MzIWFRQGBi4/GToOIRceLFosSEgYICAYGSAg0R4cOxEQJSUCDv3zNEYlAwshGRghIRgZIQAAAgBCAAAB5gLKAAYACgAAYSc3MwM3EyERMxEBct7cbfUE+v5cWvPo/wA0/vECyv02AAAB" +
            "AEIAAACcAsoAAwAAcxEzEUJaAsr9NgADAEIAAAMfAeUAAwAWACkAAHMRMxEzETQmIyIGBhUnNDY2MzIWFhURMxE0JiMiBgYVJz4CMzIWFhURQlrnQTEhNCAlL1IzMlEv50EwITUgMwM1VDI0UjEB2/4lAR81PRwyIxI2UC0sUDf+zgEfNT0cMiMSN08tLFA4/s8AAgBCAAAB7AHlABIAFgAAYRE0JiMiBgYVJzQ2NjMyFhYVESERMxEBkkQ2JDggJTBWNjZTMP5WWgEVNkYgOCQVNlQxNlcx/tkB2/4lAAIAI//2AhMB5QAPAB8AAEUiJiY1NDY2MzIWFhUUBgYnMjY2NTQmJiMiBgYVFBYWARtGcEJCcEZFcUJCcUUtRigpRS0tRigoRgpCcUZF" +
            "b0JBcEVGcUJXKkkvLkgpKUguL0kqAAADAEL/OQIiAeUAEAAXACcAAEUiJiYnNT4CMzIWFhUUBgYFETMVBxcREzI2NjU0JiYjIgYGFRQWFgE8Nlc0AwM1VzVBaTw8af7FWhERkS1EKChELC1EJiVFCi1QM480Ty1CcEZGcEG9AqJ9c3T+wgESKkkwL0opKUowL0kqAAADACT/OQIFAeUAEAAfACYAAEUiJiY1NDY2MzIWFhcVDgInMjY1NCYmIyIGBhUUFhYTETcnNTMRAQ1Caj09akE3VTMDAzNVKENSJUMtLUUoKEW9EBBaCkFwRkZwQi1PNI8zUC1VW0cxSSkqSS8wSSr+7gE+dHN9/V4AAAIAQgAAAZQB5QADABEAAHMRMxERJzQ2MzIWFwcm" +
            "JiMiBkJaIlRPJDoZOw8kGDJAAdv+JQEPD1tsGR09EA5AAAABABj/9gGIAeUAKQAAVyImJic3FhYzMjY1NC4ENTQ2NjMyFhcHJiYjIgYVFB4EFRQG2ShHPBY6GkQqKi4lOkE6JSpLNThXHDoUOyUnKSQ7QDolXwoVJxs6IB8dGhodExMeNCsrPyInJzoaHBsYGBoSEyA2LENOAAACABYAAAFaAqIAAwAHAABzETMRAzUhFYtazwFEAqL9XgGJUlIAAAEANv/2Ac0B2wAUAABFIiYmNREzERQWFjMyNjURMxEUBgYBAjtdNFobNCM1PFo0Wwo1Xj4BFP7wJzkeQzsBEP7sPl41AAABAAsAAAH0AdsABwAAcwMzEyMTMwPl2mSvOrBg2gHb/m8Bkf4l" +
            "AAEADgAAAuAB2wAPAABzAzMTIxMzEyMTMwMjAzMDyrxeiB6HNIceiF67NYkhigHb/o4Bcv6OAXL+JQFn/pkAAwARAAAB5wHbAAcACwAPAABhLwIzFxcTIRMXBzcnNzMBepQRu22HEcj+KsQzjas0g2nQEPu5Dv7sAQhCxuFAugAAAgAQ/zkB8gHbAAcACwAAVwMzEyMTMwMHExcH3s5kmSChZN6+jDJaBAHf/okBd/4hwwEfXMMAAwAcAAABoAHbAAMACAANAAB3ATMBBzU3IRUBNSEVBxwBGmr+5mpQAS7+kwFzUzEBef6HMTEhUgGJUjEhAAACAC//9gJhAsAADwAfAABFIiYmNTQ2NjMyFhYVFAYGJzI2NjU0JiYjIgYGFRQWFgFKToFMS4BN" +
            "T4BLS39PN1MwMFQ3NlQvL1QKWKFtbaBXV6BubaFXWT14WFh3PT13WFh4PQAAAgAfAAABCgK2AAMABwAAcxEzEQM1MxWtXevhArb9SgJiVFQAAgAhAAAB8wLAABgAHQAAdwE+AjU0JiMiBgcnNjYzMhYWFRQGBg8CNTchFSEBACcsE0Q2NVAfQil0TEBfNBU1L896UAGCOQEOKDsyGzU8MzU3REUyWjwrREcx1Tw5G1QAAwAe//YB7QK2AB0AIgAnAABXIiYnNxYWMzI2NjU0JiYjIgYHNzY2MzIWFhUUBgYDNTc3Byc1IRUH90RvJkAXUDEuQycnRjASJBEoEywWOFk1P26Wy3DR1QGmUgozMUAjKSNAKis/IgUFNgkKNF4+QmU5AWc55wHt0VQ4" +
            "HAAAAwAhAAACNQK2AAMACAAMAAB3EzMBBzU3IRUHETMRIf1q/v5lKAHswV3vAcf+OTo6GlS1Acv+NQADABz/9gH0ArYAHgAjACcAAFciJic3FhYzMjY2NTQmJiMiBgc3PgIzMhYWFRQGBgMnEzMDJychFfhHbyZAF1EyL0cpKEMoKUMeAREsOCVIZDVBcskzH1YjIBMBbQozMUAjKSRBLS5AIRQYPBUaDjxmP0JoOwFNMwFA/rf1VFQAAAIAKP/2Ag0CtgAVACUAAEUiJiY1NDcTMwMHPgIzMhYWFRQGBicyNjY1NCYmIyIGBhUUFhYBGkVtQEDMbdEiDCIyIj1jPUFvQypDJydDKipDJydDCkBsQlxbARv+4xIVHRA6ZUNCbkFYKUUrK0UoKEUr" +
            "K0YoAAACAB8AAAHtArYAAwAIAABzARcDAzUhFQeMAQRd/tABzikCfwP9hAJiVDoaAAMAK//2AfwCwQAhADEAPQAARSImJjU0NjY3Fy4CNTQ2NjMyFhYVFAYGBzceAhUUBgYnMjY2NTQmJiMiBgYVFBYWEzI2NTQmIyIGFRQWARNFaTokRi8DKDgdNFs6O1o0HTcoAjBFJTppRio/JSU/KilAJSVAKTJAQDIxQEAKNFw6L043DBsLMUMmNlIvL1I2JkMxCxsMN04vOlw0VSE6JiU6ISE6JSY6IQFKPjEwPT0wMT4AAAIAJwAAAgwCwAAVACUAAHMTNw4CIyImJjU0NjYzMhYWFRQHAxMyNjY1NCYmIyIGBhUUFhaT0SIMIjEjPGU8Qm5DRG5AQMwa" +
            "KkMnJ0MqKkMoKEQBHRIUHhA6Z0FDbUFAa0NcW/7lATcpRSosRSgoRSwrRCkAAQBQ//YA0gB5AAsAAFciJjU0NjMyFhUUBpEcJSUcHCUlCicbHCUlHBsnAAABAEf/dgDTAHkAEgAAVzc3BgYjIiY1NDYzMhYVFAYHB0c+IAUPCxUjJh0aKAkNQm53CAsOIxodJycdCx8YfQAAAgBG//YAyAGxAAsAFwAAVyImNTQ2MzIWFRQGAyImNTQ2MzIWFRQGhxwlJRwcJSUcHCUlHBwlJQonGh0lJR0aJwE4JhsdJSUdGyYAAAIAQv92AM4BsQASAB4AAFc3NwYGIyImNTQ2MzIWFRQGBwcTIiY1NDYzMhYVFAZCPh8FDwoVIyccGigJDUMSHCQkHBwlJW53" +
            "CAsOIxocKCcdCx8YfQG4JhsdJSUdGyYAAAIAP//2AMACygADAA8AAHcDMwMHIiY1NDYzMhYVFAZdDWANJBwkJBwdJCTcAe7+EuYmHBwlJRwcJgACACj/9gHIAtQAGwAnAAB3JzcyNjY1NCYmIyIGByc2NjMyFhYVFAYGBzcHByImNTQ2MzIWFRQG2wEbIzUeHTUkMEYVQh1tRz1eNC9VOicIKBwlJRwcJSXcvgEeNCAhMhwwLDc7QjFXOTRVNwgol+YmHBwlJRwcJgABADEBVgG2AtgADgAAUycHJzcnNxc3FwcXBycX5AiFJpR6O2M4TFegDZsqAVafVks4YTt5kyaECFIpmgAEADAAAAJPArYAAwAHAAsADwAAYRMzAyU1IRUFEzMDAzUhFQFM" +
            "ak1q/pcCAP5Gak1qdAIAArb9StZJSdYCtv1KAaVJSQAAAQAO/9gBeALdAAMAAFcBMwEOARZU/usoAwX8+wAAAQAO/9gBeALdAAMAAEUBMwEBJP7qVQEVKAMF/PsAAQBCANQBiwEpAAMAAHc1IRVCAUnUVVUAAQAU/4QB5f/SAAMAAFc1IRUUAdF8Tk4AAQAu/4wBEQLiAA8AAFcuAjU0NjY3FwYGFRQWF903TioqTjc0R01NR3Quh6BWVqCHLi8+xHp5xD8AAAEAHv+MAQEC4gAPAABXJzY2NTQmJzceAhUUBgZSNEdMTEc0N04qKk50Lz/EeXrEPi8uh6BWVqCHAAABAB7/oAEfAsoAJwAAVyImNzc2JiMjNTMyNicnJjYzMxUjIgYXFxYGBgc1" +
            "HgIHBwYWMzMV7U1MCAwEFhwcHBwWBAwITE0yKi0lBQoEDisnJysOBAoEJC0qYFhWfCYkRSUleVdXRy41bic3JAsgCCQ3J3E1LUgAAQAk/6ABJQLKACcAAFcjNTMyNicnJjY2NxUuAjc3NiYjIzUzMhYHBwYWMzMVIyIGFxcWBlYyKi0kBAoDDSsnJysNAwoFJS0qMk1NCQwEFhwcHBwWBAwITGBILTVxJzckCCALJDcnbjUuR1dXeSUlRSQmfFZYAAMAT/+gAS4CygADAAcACwAAVxEzESM1MxUDNTMVT0wnurq6YAMq/NZISALjR0cAAAMAJP+gAQMCygADAAcACwAAVxEzESM1MxUDNTMVt0zfurq6YAMq/NZISALjR0cAAAIARQHWAUwCygAD" +
            "AAcAAFMnMwcjJzMH/RVkFtwVYxUB1vT09PQAAQBFAdYAqALKAAMAAFMnMwdaFWMVAdb09AAFADX/pgK6AjQAKAA3AEMARwBOAABFIi4CNTQ+AjMyFhYVFAYHJz4CNTQmJiMiBgYVFBYWMzI2NxcGBiciJiY1NDY2MzIWFRUUBicyNjU0JiMiBhUUFhc1MxUjNTcnNTMRAXpEd1gyM1p5RVyNURETTQ4RCDlrS0xzPz1wSDVUIDIsblEnPycnPycwPTwtJCsrJCEtLJK61goKQVoxWHdGRndZMlSSXytFHgQUKTIgT287QHNPTnI/HR0zJie0J0IpKUMnLy1tLDA/LyUmLi8lJS84OztKRkNF/ugAAgA6//YChwLBABcALgAAYQEmJjU0NjYzMhYW" +
            "FwcmJiMiBhUUFhcBBSImJjU0NjcXBgYVFBYWMzI2NxcOAgIZ/rQnJjJYOSpFNRJBFzcnLTweHgFx/plFaDlEQSsoLiRBKjVKEzsUQU8BZCpMLjVTMRssHDsgJzYrJDIh/m4KNl89P2YeOBRFMCc4HywiRRsrGQABAGL/fgC0AvwAAwAAVxEzEWJSggN+/IIAAAIAOf+cAgsDGgAqAC4AAEUiJic3FhYzMjY1NC4FNTQ2NjMyFhcHJiYjIgYVFB4FFRQGBxEzEQEiTHEsPyBUOT1LJDxIRzwkOWI9P2giPx9EKTpCJT1HSTwlfnlCCjw5Py00ODInMB8ZHStGNTtTLTUrPyQoMjAjKx4ZHi5JN1xoWgN+/IIAAgA7AHAB4wItAAMABwAAUzUhFQMz" +
            "ESM7Aaj9U1MBJlFRAQf+QwACADsAswHjAeoAAwAHAABTNSEVBTUhFTsBqP5YAagBmVFR5lFRAAEAOwBxAeMCLgAHAABTNQUVBTUlFTsBqP5YAV8B01u+Qb5alSIAAQA7AHEB4wIuAAcAAGUlNSUVBTUFAeP+WAGo/qEBX3G+Qb5blSKVAAEANgEWAekBmQAXAABBIi4CIyIGByc2NjMyHgIzMjY3FwYGAWYcKiYlGBopETMZQSsdKyYkFhkpETMZQQEWDhIOFBQzJSUNEw4VEzMkJgAAAQA1AckBkALKAAcAAEEnMwcjEzMTAURzJHRMjzyQAcnPzwEB/v8AAAUAMv/2AmMCwAADABMAHwAvADsAAHMBMwEFIiYmNTQ2NjMyFhYVFAYGJzI2NTQm" +
            "IyIGFRQWAyImJjU0NjYzMhYWFRQGBicyNjU0JiMiBhUUFj4BvVv+QwE8J0AmJkAnJ0EmJkAoHiYnHR0mJvomQCYlQCcoQCYmPykeJicdHSUlArb9SgomPygnPyYmPycoPyZHJx8eJyceHycBaiZAJyg+JiY+KCdAJkcnHx8mJh8fJwABACgCGwDxAuQAAwAAUyc3F8igR4ICG4NGoQD//wAoAhsA8QLkBAYAXwAAAAAAAAAOAK4AAQAAAAAAAQAHAAAAAQAAAAAAAgAHAAcAAQAAAAAAAwAHAAAAAQAAAAAABAAHAAAAAQAAAAAABQALAA4AAQAAAAAABgAHAAAAAwABBAkAAACoABkAAwABBAkAAQAOAMEAAwABBAkAAgAOAM8AAwABBAkAAwAO" +
            "AMEAAwABBAkABAAOAMEAAwABBAkABQAWAN0AAwABBAkABgAOAMEAAwABBAkADgA2APNIZFJUZXh0UmVndWxhclZlcnNpb24gMS4wAEMAbwBwAHkAcgBpAGcAaAB0ACAAMgAwADIAMQAgAFQAaABlACAATwB1AHQAZgBpAHQAIABQAHIAbwBqAGUAYwB0ACAAQQB1AHQAaABvAHIAcwAgACgAaAB0AHQAcABzADoALwAvAGcAaQB0AGgAdQBiAC4AYwBvAG0ALwBPAHUAdABmAGkAdABpAG8ALwBPAHUAdABmAGkAdAAtAEYAbwBuAHQAcwApAEgAZABSAFQAZQB4AHQAUgBlAGcAdQBsAGEAcgBWAGUAcgBzAGkAbwBuACAAMQAuADAAaAB0AHQA" +
            "cABzADoALwAvAHMAYwByAGkAcAB0AHMALgBzAGkAbAAuAG8AcgBnAC8ATwBGAEwAAAMAAAAAAAD/nAAyAAAAAAAAAAAAAAAAAAAAAAAAAAAAAQAB//8ADw==";
        public const string TitleFont =
            "AAEAAAALAIAAAwAwT1MvMnJfc4QAAAE4AAAAYGNtYXAIWQdOAAADHAAAAKZnYXNwAAAAEAAAI3wAAAAIZ2x5ZsJDeHAAAASIAAAc9mhlYWQuiv2TAAAAvAAAADZoaGVhByUCNwAAAPQAAAAkaG10eMU7D78AAAGYAAABhGxvY2Fn7G7JAAADxAAAAMRtYXhwAGkAVQAAARgAAAAgbmFtZUxcrWUAACGAAAAB2nBvc3T/nwAyAAAjXAAAACAAAQAAAAEZmmXFXnNfDzz1CAMD6AAAAADc2+X+AAAAAOddusr/fv8uA7wDIAAAAAYAAgAAAAAAAAABAAAD6P78AAAD1v9+/wMDvAABAAAAAAAAAAAAAAAAAAAAYQABAAAAYQBPAAUABAABAAEAAAAA" +
            "AAAAAAAAAAAAAQABAAQCPAGQAAUAAAKKAlgAAABLAooCWAAAAV4AMgEgAAAAAAAAAAAAAAAAAAAAAQAAAAAAAAAAAAAAAGZyYWcAQAAgAH4D6P78AAAD6AEEAAAAAQAAAAAB4AK8AAAAIAAJArEASwK+ABgCbgBMAqsAKQLkAEwCTgBMAjYATAMEACkCyABMAQsATAHuABcCoABMAiYATANKAEwCzQBMAxoAKAJcAEwDNAApAnQATAIsABoCawAYArIARAK4ABgD1gAaAroAGAKgABYCTQAiAkQAHwJEAD0B5wAeAkQAHwIWAB4BkwAMAj8AHgInAD0A6gA0APL/fgH/AD0A6AA9A10APQInAD0CMwAeAkQAPQJEAB8BqQA9Aa4AEwF6ABMCBQAx" +
            "Af4ABALyAAgB/QAMAgYACwHDABkCjwApAWMAGgIdABwCHAAYAlcAHAIhABUCMgAiAgoAGgIkACUCMgAhAMgAAAEiAEgBFAA9AQ8APgENADcBBgA2AfoAIQHrACoCgQArAZEACQGRAAkBzQA9AeEAAAErACgBKwAYAUYAGQFGACABVQBJAVUAIAGqAD0A8gA9AuEAKgKdADIBGgBbAkgAMAIjADUCIwA1AiMANQIjADUCIwAxAcMALQKSACgAAAAoASUAKAAAAAIAAAADAAAAFAADAAEAAAAUAAQAkgAAABAAEAADAAAALwA5AEAAWgBgAHoAfv//AAAAIAAwADoAQQBbAGEAe///AAAABQAA/8AAAP+6AAAAAQAQAAAALAAAADYAAAA+AAAAPwBE" +
            "AFIARwBXAF4AVQBTAEwATQBGAFgAQQBKAEAASABCAEMAWwBZAFoARQBUAFAASQBRAF0ASwBgAE4AVgBPAFwAAAAAACMAPQB3AKoA1AD0AQ4BRgFgAWwBiwGmAbgB1wH2Ai4CWAKZAsgDBQMYAzwDUQNxA5YDswPSBA0ESwR6BLcE8AUUBWIFiAWkBdIF6wX3BjUGWwaNBssHBwcnB2MHdgeZB6wHzAfuCAkIKAhaCGwInAjbCPcJNwlyCYcJ4QobChsKMQpRCncKpwrECv8LHQtAC08LXgtqC3YLkwuwC+sMJgw+DFYMbAx6DOgNMQ0+DYENlQ2oDbsNzw33DgsOZQ5zDnsABABLAAACZAK8AAMABwALAA8AAHMRIRElIREhFzcXBxMXBydLAhn+" +
            "WgEz/s0XMNYxBTHfMQK8/URzAdaYMdYxAQwy3zIAAAIAGAAAAqYCvAAHAAsAAHMBMwEjAzMDNzUhFRgBIFABHnzgKuIUAXMCvP1EAjf9yYdkZAACAEwAAAJGArwAJAAoAABzNTMyNjU0JiYjIzUzMjY1NCYjIzUzMhYWFRQGBzcWFhUUBgYjIREzEZvJNToaMiPJuC02Ni24u0deLj07CUJKNWdL/u1zZEIrHTIeZC4tLS5kNFIvN1QaJBtiQjZaNwK8/UQAAAEAKf/2ApACxgAhAABFIi4CNTQ+AjMyFhcHJiYjIg4CFRQeAjMyNjcXBgYBikyBYDQ0YIFMVXwwTh9ZOzRWPyIiP1Y0QFkfTjCCCjdjg0tLg2I4ODBOIiYkQ1w3N1xDJCciTjE4" +
            "AAIATAAAArsCvAAXABsAAHM1MzI2NjU0JiYjIzUzMh4CFRQOAiMhETMRm7hIbT0+bUe4u0yCYTY2YIJL/vRzaT5vSUhuPmk1X39LSoBfNQK8/UQAAAQATAAAAiMCvAADAAcACwAPAABzETMRIzUhFQE1IRUBNSEVTHMkAYj+eAFm/poBgwK8/URpaQEzZWUBIGlpAAADAEwAAAIQArwAAwAHAAsAAHMRMxEDNSEVATUhFUxzJAFk/pwBdQK8/UQBLGlpASdpaQAAAQAp//YC3gLGACUAAEUiLgI1ND4CMzIWFwcmJiMiBgYVFBYWMzI2NjUXITUhFRQGBgGISIBgNzdhg0xTjjBOH2g8SG08PWhCRmU2SP7VAVpZmgo4Y4NLS4JjN0A7TiwvP3BK" +
            "SnFAM2VKNGkQfaZSAAMATAAAAnwCvAADAAcACwAAcxEzESERMxEBNSEVTHMBSnP+HwGHArz9RAK8/UQBNmlpAAABAEwAAAC/ArwAAwAAcxEzEUxzArz9RAABABf/9gGrArwAEQAAVyImJzcWFjMyNjY1ETMRFAYG0D1fHVERNB8iMBpzN2IKMSlKGhwcNCQB5P4lRmo7AAIATAAAAokCvAAGAAoAAGEBATMBNQEhETMRAfP+vAE9k/6iAWj9w3MBbQFP/pQ//nECvP1EAAIATAAAAgkCvAADAAcAAHMRMxEjNSEVTHMkAW4CvP1EaWkAAAEATAAAAv4CvAAPAABzETMBIwEzESMRFwMjAzcRTFABIzQBI1BzGthQ2BoCvP4hAd/9RAHyB/6dAWMH" +
            "/g4AAwBMAAACgQK8AAQACAANAABzETMXESEBNwEHJxEzEUxQIwFy/l0OAaMOI3MCvIT9yAIjmf3dmXsCQf1EAAACACj/9gLxAsYAEwAlAABFIi4CNTQ+AjMyHgIVFA4CJzI2NjU0LgIjIgYGFRQeAgGOS4JiNzdhgUtLgWI3N2GBTEdrPSNAVzVGaz0jP1gKOGODS0uCYzc3Y4NLS4NiOG5AcUo3W0MkP3BKN11CJQAAAgBMAAACOAK8ABUAGQAAUzUzMjY2NTQmJiMjNTMyFhYVFAYGIwERMxGbryQ3ICA3JK+1Qmk9PWlC/vxzAQhkHTUkJDUdZDZiQkJiNv74Arz9RAAAAwAp/9ADGQLGABMAFwApAABFIi4CNTQ+AjMyHgIVFA4CFwE3ASUy" +
            "NjY1NC4CIyIGBhUUHgIBj0uCYjc3YYFLS4FiNzdhgfb+xUoBO/50R2s9I0BXNUZrPSM/WAo4Y4NLS4JjNzdjg0tLg2I4JgE7Sv7FSkBxSjdbQyQ/cEo3XUIlAAMATAAAAl0CvAATABcAGwAAUzUzMjY1NCYjIzUzMhYWFRQGBiMBETMRIQM3AZuxNTs6NbK3QmQ3N2RC/vpzAQ31awEbASlfNzEsPGQ1Wzo9WjL+1wK8/UQBMCf+qQABABr/9gIFAsYAKgAARSImJzcWFjMyNjU0LgU1NDY2MzIWFwcmJiMiBhUUHgUVFAYBD1N0Lk4dUD46RSQ7R0c7JD1oQEVtIk4eQSo0OyQ7R0c7JIUKPDpOKi8wKiMsHRcdLEY2PlcuNipOIiEqJiAnGxge" +
            "L0o4Xm4AAAIAGAAAAlMCvAADAAcAAHMRMxEBNSEV/HP+qQI7Aqj9WAJTaWkAAQBE//YCbgK8ABUAAEUiJiY1ETMRFBYWMzI2NjURMxEUBgYBWk9+SXMrSi4vSCpzSHwKSH1PAbL+TzNLKSlLMgGy/k1PfEgAAQAYAAACoAK8AAcAAGEBMxMjEzMBATP+5X3dLN97/uMCvP3JAjf9RAAAAQAaAAADvAK8AA8AAGEDMxMjEzMTIxMzAyMDMwMBAOZxrR6pUKkerXHmUKoeqgK8/eUCG/3lAhv9RAIa/eYAAAMAGAAAAqICvAAHAAsADwAAYQMjATMTMwEhARcDEycTMwIczhX+64jPFQES/XYBCk/Y/0/MgQE4AYT+2v5qAXZD/s0BT0MBKgAAAgAW" +
            "AAACigK8AAcACwAAQQEzEyMTMwEDETMRASf+74XVPtWD/u1gcwEYAaT+sQFP/lz+6AFg/qAAAAMAIgAAAicCvAADAAgADQAAdwEzAQc1NyEVATUhFQciAX6H/oKHYwGa/hoB7mRQAhz95FBQGWkCU2lQGQAAAwAf//YCBwHqABAAHwAmAABFIiYmNTQ2NjMyFhYVFRQGBicyNjU0JiYjIgYGFRQWFhc1Nyc1MxEBBkFpPT1pQTdVMjFWJT1LIj0pKD0jIz2pExNuCkJxRkdxQy9SNIo0Ui9oUkArQiUlQisrQiVegXV0dv4gAAMAPf/2AiUC0AAQABcAJwAARSImJjU1NDY2MzIWFhUUBgYlETMRBxcVNzI2NjU0JiYjIgYGFRQWFgE+N1YxMlY2" +
            "QWk9PWn+vm4TE4EoPSMjPSgoPiIiPgovUjSKNFIvQ3FHRnFCCgLQ/pp0dYFeJUIrK0IlJUIrK0IlAAABAB7/9gHVAeoAHQAARSImJjU0NjYzMhYXByYmIyIGBhUUFhYzMjY3FwYGARpHc0JCc0c4YSJIFTsjKT8jIz8pIzsVSCJhCkJyRkdxQisoSRkZJUArKkElGRlJKCsAAwAf//YCBwLQABAAIAAnAABFIiYmNTQ2NjMyFhYVFRQGBicyNjY1NCYmIyIGBhUUFhYFIzU3JxEzAQZBaT09aUE3VTIxViUpPSIiPSgpPSMjPQEXbhMTbgpCcUZHcUMvUjSKNFIvaCVCKytCJSVCKytCJV6BdXQBZgABAB7/9gH7AeoAJQAARSImJjU0NjYzMhYW" +
            "FRQGByE1IQcuAiMiBgYVFBYWMzI2NxcGBgEcSHNDQnFFQ2c7AwP+dgFRKQIeNygqPiIkQislPxZGI2QKQXJHR3FCPmxFDBkPWiQsPCAkQS0tRCUaGUcpKgACAAwAAAHFAtoAEAAUAABzETQ2NjMyFhcHJiYjIgYVEQM1IRV/MVc5LD4bRwwcFigr4QFyAh83VDAeHEcMDiso/eABfGRkAAADAB7/LgICAeoAEwAkADQAAEUiJic3FhYzMjY1NTcnNTMRFAYGJyImJjU0NjYzMhYWFRUUBgYnMjY2NTQmJiMiBgYVFBYWAQVMciNIHUo0QUwTE25AclBAZzs7Z0A5VjAxViIoPCEhPCgoPSIiPdI3MkgkJEM6dmprgf40RWc63D9uRERsPy5RNnY1" +
            "Ui5oIj0pKT0iIj0pKD4iAAACAD0AAAH0AtAAEgAWAABhETQmIyIGBhUnNDY2MzIWFhURIREzEQGGPTAgMhwrMFU1NlQw/kluARUwPhwyIBg3VTEwVTj+0wLQ/TAAAgA0AAAAtgK8AAMADwAAcxEzEQMiJjU0NjMyFhUUBj5uNxwlJRwdJCQB4P4gAjgmHBwmJhwcJgAC/37/LgDBArwAEAAcAABXIiYnNxYWMzI2NREzERQGBhMiJjU0NjMyFhUUBg0zQRtHDB4WGyduL0xGHCUlHB0kJNIgH0cQDyEgAgr99zdLJwMKJhwcJiYcHCYAAAIAPQAAAfoC0AAGAAoAAGEnNzMDNxMhETMRAW7LyoPoBe3+Q2716/74P/7pAtD9MAAAAQA9AAAAqwLQ" +
            "AAMAAHMRMxE9bgLQ/TAAAwA9AAADKQHqAAMAFgApAABzETMRMxE0JiMiBgYVJzQ2NjMyFhYVETMRNCYjIgYGFSc+AjMyFhYVET1u0TwsHi8cKzBSMzNSMNE8LB0wHD4FNlUzNFQyAeD+IAEeMDUYLSAYN1AtLFA4/soBHjA1GC0gGDdQLSxQOP7KAAIAPQAAAfQB6gASABYAAGERNCYjIgYGFSc0NjYzMhYWFREhETMRAYY9MCAyHCswVTU2VDD+SW4BFTA+HDIgGDdVMTdXL/7TAeD+IAACAB7/9gIVAeoADwAfAABFIiYmNTQ2NjMyFhYVFAYGJzI2NjU0JiYjIgYGFRQWFgEZRnJDQ3JGR3JDQ3JHKT8jJD4pKD8jIz8KQ3JGRnBDQnFGRnJD" +
            "aiVCKipAJSVAKipCJQAAAwA9/zgCJQHqABAAFwAnAABFIiYmNTU0NjYzMhYWFRQGBgURMxUHFxETMjY2NTQmJiMiBgYVFBYWAT43VjEyVjZBaT09af6+bhMTgSg9IyM9KCg+IiI+Ci9SNIo0Ui9DcUdGcUK+AqiBdXT+wgEmJUIrK0IlJUIrK0IlAAMAH/84AgcB6gAQAB8AJgAARSImJjU0NjYzMhYWFRUUBgYnMjY1NCYmIyIGBhUUFhYTETcnNTMRAQZBaT09aUE3VTIxViU9SyI9KSg9IyM9qRMTbgpCcUZHcUMvUjSKNFIvaFJAK0IlJUIrK0Il/toBPnR1gf1YAAIAPQAAAZ8B6gADABEAAHMRMxERJzQ2MzIWFwcmJiMiBj1uJlFSJDoZ" +
            "SA0gFS48AeD+IAELE1txGh1KDgw6AAABABP/9gGQAeoAKQAAVyImJic3FhYzMjY1NC4ENTQ2NjMyFhcHJiYjIgYVFB4EFRQG2ihKPhdGGUEpJSYkOT85JCtPNzpZHkYVNiMhJCQ5PzkkYgoVJxxGHR0WFRYYERIfNisuQiQpKUYaGhQTFBYQEyE3LEZSAAACABMAAAFnAqgAAwAHAABzETMRAzUhFYZu4QFUAqj9WAF8ZGQAAAEAMf/2AdMB4AAUAABFIiYmNREzERQWFjMyNjURMxEUBgYBAj1fNW4XLR8wM241Xgo2Xz4BF/7uIzEaOTUBEv7pP181AAABAAQAAAH6AeAABwAAcwMzEyMTMwPf23qnSKh12wHg/nkBh/4gAAEACAAAAuoB4AAP" +
            "AABzAzMTBxMzEycTMwMjAzMDycFygiJ/QH8ignLBQIIkggHg/qMBAV7+ogEBXf4gAUz+tAADAAwAAAHxAeAABwALAA8AAGEnJwMzFxcTIRMXBzcnNzMBbYoUuoV7E8n+G8JAgqZBeH/LEgEDshH+4wENT77fTrMAAAIAC/84AfsB4AAHAAsAAFcDMxMjEzMDBxMXB9jNeYwjlHrf05U+WQUB5f6cAWT+G8MBM3DDAAMAGQAAAaYB4AADAAgADQAAdwEzAQc1NyEVATUhFQcZAQyB/vSBZAEj/osBe2Q8AWj+mDw8KGQBfGQ8KAAAAgAp//YCZgLGAA8AHwAARSImJjU0NjYzMhYWFRQGBicyNjY1NCYmIyIGBhUUFhYBSU+DTk2CT1CCTU2BUTRM" +
            "KytNMzNNKipNClmibm6hWFihb26iWGw4cFVUcDc3b1VVcDgAAAIAGgAAARcCvAADAAcAAHMRMxEDNTMVpnH98wK8/UQCVWdnAAIAHAAAAfcCxgAYAB0AAHcBPgI1NCYjIgYHJzY2MzIWFhUUBgYPAjU3IRUcAQIgKBI9LzJMHlApeE9BYjYVMizGlGMBeEQBEiI2MBkvNTI1QkdJNF09LEVFLs1HRCNnAAMAGP/2AfQCvAAdACIAJwAAVyImJzcWFjMyNjY1NCYmIyIGBzc2NjMyFhYVFAYGAzU3NwcnNSEVB/ZGcSdOFUwtKz4jI0EuEiYPMxUvFjZXM0Bym7uKw+4BsWMKMzFOICYgOiYoOB8FBUIICzRdP0RoOgFhRNoD4L1nRCMAAAMAHAAA" +
            "AjsCvAADAAgADAAAdxMzAwc1NyEVBxEzERz5gv98MQHu03H6AcL+PkZGIWe0Acr+NgAAAwAV//YB/QK8AB4AIwAnAABXIiYnNxYWMzI2NjU0JiYjIgYHNz4CMzIWFhUUBgYDJxMzAycnIRX3SXInThVNMCxCJiU9Iyg/HgMQKjgmSmU0Q3bFPx9pJDEUAXcKMzFOICYgPCkrOR0SF0gVGw4+Zz9Eaj0BST8BPv615GdnAAACACL/9gIRArwAFQAlAABFIiYmNTQ3EzMDBz4CMzIWFhUUBgYnMjY2NTQmJiMiBgYVFBYWARlGcEFDv4XMKgofMyY9YzxCcUUmPCMjPCYmPCIiPApBbkNgYgES/uEZFyESOWVERHBCbCQ/Jyc+IyQ9Jyc/JAAAAgAa" +
            "AAAB7wK8AAMACAAAcxMzAwM1IRUHfv9y+dwB1TECdv2KAlVnRiEAAwAl//YB/wLHACEAMQA9AABFIiYmNTQ2NjcHLgI1NDY2MzIWFhUUBgYHJx4CFRQGBicyNjY1NCYmIyIGBhUUFhYTMjY1NCYjIgYVFBYBEkhqOyVHMQMoNxw1Xjs8XTUcNikDMkYlOmtIJTkhITklJTkhITklLDg4LCs5OQo0XTsvTzgMIAsyRCU4VTAwVTglRDILIAw4Ty87XTRoHjQhIjMeHjMiITQeAUA4LCw3NywsOAAAAgAhAAACEALGABUAJQAAcxM3DgIjIiYmNTQ2NjMyFhYVFAcDEzI2NjU0JiYjIgYGFRQWFonNKQofMic8ZDxDcEVGcEFDvwsmPCIiPCYmPCMj" +
            "PQEfGRYiEjlmQ0RwQkFtRGBi/u4BSCQ+Jig+JCQ+KCc9JAABAEj/9gDaAIoACwAAVyImNTQ2MzIWFRQGkSApKSAgKSkKKx8gKiogHysAAAEAPf9qAN0AigASAABXNzcGBiMiJjU0NjMyFhUUBgcHPUQlBhALFycrIB4tCw5KdX8KDBAnHiAtLSANIxuIAAACAD7/9gDQAb8ACwAXAABXIiY1NDYzMhYVFAYDIiY1NDYzMhYVFAaHICkpICApKSAgKSkgICkpCisfICoqIB8rATUrHyAqKiAfKwAAAgA3/2oA1wG/ABIAHgAAVzc3BgYjIiY1NDYzMhYVFAYHBxMiJjU0NjMyFhUUBjdEJQYQCxcnLB8eLQsOShMgKSkgICkpdX8KDBAnHiAtLSAN" +
            "IxuIAcErHyAqKiAfKwAAAgA2//YAyALQAAMADwAAdwMzAwciJjU0NjMyFhUUBlUPcw8rICkpICApKegB6P4Y8isfICoqIB8rAAIAIf/2Ac8C2gAbACcAAHc1MzI2NjU0JiYjIgYHJzY2MzIWFhUUBgYHNwcHIiY1NDYzMhYVFAbWGyExGxowIStDFFAecUk/YTYvVjswCjAgKSkgICkp6MEZLR4eLBgvLkJBRTJZOjZUOAsxkfIrHyAqKiAfKwABACoBRwG9AtoADgAAUycHJzcnNxc3FwcXBycX3gWBLpJ5R141WlieEJcsAUeeV1k1Xkd5ki6BBWMsmAAEACsAAAJWArwAAwAHAAsADwAAYRMzAyU1IRUFEzMDAzUhFQFEbl1u/ooCC/42bl1u" +
            "fwIMArz9RNJYWNICvP1EAaFYWAAAAQAJ/9gBiALkAAMAAFcBMwEJARhn/ugoAwz89AAAAQAJ/9gBiALkAAMAAEUBMwEBIf7oZwEYKAMM/PQAAQA9AMsBkAEzAAMAAHc1IRU9AVPLaGgAAQAA/3kB4f/YAAMAAFU1IRUB4YdfXwAAAQAo/4kBEwLpAA8AAFcuAjU0NjY3FwYGFRQWF9Q1TSoqTTU/QklJQncviKJXV6KILzg9wXp5wj0AAAEAGP+JAQMC6QAPAABXJzY2NTQmJzceAhUUBgZXP0JJSUI/NU0qKk13OD3CeXrBPTgviKJXV6KIAAABABn/oAEmAtAAJwAAVyImNzc2JiMjNTMyNicnJjYzMxUjIgYXFxYGBgc1HgIHBwYWMzMV7lFN" +
            "BwsDFBwcHBwUAwsHTVE4MCodBAkEDy8sLC8PBAkDHCowYFdTgiMgVSEif1NXVyUqbyo6JgwmCiU6KnIqJVcAAQAg/6ABLQLQACcAAFcjNTMyNicnJjY2NxUuAjc3NiYjIzUzMhYHBwYWMzMVIyIGFxcWBlg4MCocAwkDDi8sLC8OAwkEHSowOFFOCAsDFBwcHBwUAwsHTWBXJSpyKjolCiYMJjoqbyolV1dTfyIhVSAjglNXAAMASf+gATUC0AADAAcACwAAVxEzESM1MxUDNTMVSVwvv7+/YAMw/NBXVwLZV1cAAAMAIP+gAQwC0AADAAcACwAAVxEzESM1MxUDNTMVsFzsv7+/YAMw/NBXVwLZV1cAAAIAPQHGAW0C0AADAAcAAEEDMwMjAzMD" +
            "AQ4ZeBn+GXgZAcYBCv72AQr+9gAAAQA9AcYAtQLQAAMAAFMDMwNWGXgZAcYBCv72AAUAKv+iArcCNgAoADcAQwBHAE4AAEUiLgI1ND4CMzIWFhUUBgcnPgI1NCYmIyIGBhUUFhYzMjY3FwYGJyImJjU0NjYzMhYVFRQGJzI2NTQmIyIGFRQWFzUzFSM1Nyc1MxEBc0V4WjIzXHpGXo9RERNeDxIJNWZJS247OWpHMlAfPCxvUyZAJydAJjA7OisfJSUfHiYmjr3hCwtNXjJZeEZHeFoyVJRgK0ceAxMsNSBMaTc8bk1LbTsbGz0mKLYnQykqQygtL3AuLkspICEoKSAgKUVGRkxGREb+5AACADL/9gKTAscAFwAuAABhASYmNTQ2NjMyFhYXByYm" +
            "IyIGFRQWFwEFIiYmNTQ2NxcGBhUUFhYzMjY3Fw4CAg/+tCUlNFo6LEg3Ek8WMyUmNBwZAXf+jUhrO0VDMyUoITwnM0MRSBVCUAFrKUotNVUyHS8cRh4mLSIiLB3+XQo3YT4/ZB9DFDstJDIbKh1UGikYAAEAW/9+AL8DAgADAABXETMRW2SCA4T8fAAAAgAw/5wCEQMgACoALgAARSImJzcWFjMyNjU0LgU1NDY2MzIWFwcmJiMiBhUUHgUVFAYHETMRARtMcS5NHU43OkUkO0dHOyQ9aEA+aiJNHj8jODwlPEdIPCWFgVAKPDpNKjQyLiMsHRcdLEY2PlcuNipNIiYrKyAnGxgeL0o4Xm5aA4T8fAACADUAaQHuAjYAAwAHAABTNSEVATMRIzUB" +
            "uf7xZmYBHWRkARn+MwAAAgA1AKoB7gH0AAMABwAAUzUhFQU1IRU1Abn+RwG5AZBkZOZkZAABADUAZAHuAjoABwAAUzUFFQU1JRU1Abn+RwFdActvw1DDb5AoAAEANQBkAe4COgAHAABlJTUlFQU1BQHu/kcBuf6jAV1kw1DDb5AokAABADEBEAHzAagAFwAAQSIuAiMiBgcnNjYzMh4CMzI2NxcGBgFmHSskIxYXKRI+G0crHSskIxYXKRI+G0cBEA4TDhQUPykpDhMOFBQ/KCoAAAEALQHJAZYC0AAHAABBJzMHIxMzEwE7cC5xW5BIkQHJzMwBB/75AAAFACj/9gJqAsYAAwATAB8ALwA7AABzATMBBSImJjU0NjYzMhYWFRQGBicyNjU0JiMi" +
            "BhUUFgEiJiY1NDY2MzIWFhUUBgYnMjY1NCYjIgYVFBYyAcFt/j8BPCdBJiZAKChBJiZAKRkfIBgYHh7+8ydBJiZAKChBJiZAKRkeHxgYHh4CvP1ECiZAKCg/JiY/KChAJlUgGRggIBgZIAFgJkAoKD8mJj8oKEAmVSAZGR8fGRkgAAABACgCGwD9AvAAAwAAUyc3F8ujVYACG4BVowD//wAoAhsA/QLwBAYAXwAAAAAAAAAOAK4AAQAAAAAAAQAIAAAAAQAAAAAAAgAHAAgAAQAAAAAAAwAIAAAAAQAAAAAABAAIAAAAAQAAAAAABQALAA8AAQAAAAAABgAIAAAAAwABBAkAAACoABoAAwABBAkAAQAQAMIAAwABBAkAAgAOANIAAwABBAkAAwAQ" +
            "AMIAAwABBAkABAAQAMIAAwABBAkABQAWAOAAAwABBAkABgAQAMIAAwABBAkADgA2APZIZFJUaXRsZVJlZ3VsYXJWZXJzaW9uIDEuMABDAG8AcAB5AHIAaQBnAGgAdAAgADIAMAAyADEAIABUAGgAZQAgAE8AdQB0AGYAaQB0ACAAUAByAG8AagBlAGMAdAAgAEEAdQB0AGgAbwByAHMAIAAoAGgAdAB0AHAAcwA6AC8ALwBnAGkAdABoAHUAYgAuAGMAbwBtAC8ATwB1AHQAZgBpAHQAaQBvAC8ATwB1AHQAZgBpAHQALQBGAG8AbgB0AHMAKQBIAGQAUgBUAGkAdABsAGUAUgBlAGcAdQBsAGEAcgBWAGUAcgBzAGkAbwBuACAAMQAuADAAaAB0" +
            "AHQAcABzADoALwAvAHMAYwByAGkAcAB0AHMALgBzAGkAbAAuAG8AcgBnAC8ATwBGAEwAAAADAAAAAAAA/5wAMgAAAAAAAAAAAAAAAAAAAAAAAAAAAAEAAf//AA8=";
    }

    public static class Theme
    {
        public static readonly Color Back = Color.FromArgb(0x13, 0x14, 0x17);
        public static readonly Color Card = Color.FromArgb(0x1A, 0x1C, 0x20);
        public static readonly Color Line = Color.FromArgb(0x2C, 0x2F, 0x35);
        public static readonly Color Edge = Color.FromArgb(0x4A, 0x4F, 0x59);
        public static readonly Color Orange = Color.FromArgb(0xF2, 0xA1, 0x54);
        public static readonly Color Dark = Color.FromArgb(0x1D, 0x12, 0x06);
        public static readonly Color Green = Color.FromArgb(0x4F, 0xA8, 0x73);
        public static readonly Color Live = Color.FromArgb(0x6C, 0xC7, 0x91);
        public static readonly Color Blue = Color.FromArgb(0x42, 0xD0, 0xF6);
        public static readonly Color Text = Color.FromArgb(0xEC, 0xEB, 0xE7);
        public static readonly Color Muted = Color.FromArgb(0xA9, 0xAC, 0xB4);

        static PrivateFontCollection fonts;
        static FontFamily text, title;
        static Bitmap logo;

        // Daca fontul nu se poate incarca, ramane cel din Windows.
        static void LoadFonts()
        {
            fonts = new PrivateFontCollection();
            try
            {
                foreach (string s in new string[] { Art.TextFont, Art.TitleFont })
                {
                    byte[] b = Convert.FromBase64String(s);
                    IntPtr p = Marshal.AllocCoTaskMem(b.Length);   // trebuie sa ramana cat merge programul
                    Marshal.Copy(b, 0, p, b.Length);
                    fonts.AddMemoryFont(p, b.Length);
                }
                foreach (FontFamily f in fonts.Families)
                {
                    if (!f.IsStyleAvailable(FontStyle.Regular)) continue;
                    if (f.Name == "HdRText") text = f;
                    else if (f.Name == "HdRTitle") title = f;
                }
            }
            catch (Exception) { text = null; title = null; }
        }

        public static Font Make(float px, FontStyle style)
        {
            if (fonts == null) LoadFonts();
            if (text == null || title == null) return new Font("Segoe UI", px, style, GraphicsUnit.Pixel);
            return new Font(style == FontStyle.Bold ? title : text, px, FontStyle.Regular, GraphicsUnit.Pixel);
        }

        public static void DrawLogo(Graphics g, RectangleF box)
        {
            if (logo == null)
                using (MemoryStream m = new MemoryStream(Convert.FromBase64String(Art.LogoPng)))
                using (Bitmap t = new Bitmap(m)) logo = new Bitmap(t);
            InterpolationMode was = g.InterpolationMode;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.DrawImage(logo, box);
            g.InterpolationMode = was;
        }

        public static GraphicsPath Round(RectangleF r, float k)
        {
            float d = Math.Min(k * 2, Math.Min(r.Width, r.Height));
            GraphicsPath p = new GraphicsPath();
            p.AddArc(r.Left, r.Top, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Top, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.Left, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        public static void DrawBox(Graphics g, RectangleF r, float k, Color fill, Color edge)
        {
            using (GraphicsPath p = Round(r, k))
            using (Brush b = new SolidBrush(fill))
            using (Pen e = new Pen(edge, 1.2f)) { g.FillPath(b, p); g.DrawPath(e, p); }
        }

        public static void DrawText(Graphics g, string t, float px, FontStyle st, Color c, RectangleF box, StringAlignment al)
        {
            using (Font f = Make(px, st))
            using (Brush b = new SolidBrush(c))
            using (StringFormat sf = new StringFormat())
            {
                sf.Alignment = al; sf.LineAlignment = StringAlignment.Center;
                g.DrawString(t, f, b, box, sf);
            }
        }
    }

    public class ClickedArgs : EventArgs
    {
        public readonly string Id;
        public ClickedArgs(string id) { Id = id; }
    }

    public class Spot
    {
        public readonly string Id;
        public readonly RectangleF Box;
        public Spot(string id, float x, float y, float w, float h) { Id = id; Box = new RectangleF(x, y, w, h); }
    }

    public enum Page { Home, Settings, Confirm }

    // Fereastra mica a meniului. Desenata la 600 x 488 si scalata dupa monitor.
    public class MenuView : Control
    {
        public const float W = 600, H = 488;
        const float Top0 = 96, L = 24, R = 576;
        public static readonly string[] Sizes = { "Full", "Large", "Medium", "Small" };
        public const int MinArrow = 50, MaxArrow = 200;
        static readonly string[] Spots = { "Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom", "Bottom right" };

        // Ce arata meniul; le pune fereastra principala.
        public bool Auto, WheelResize, OnTop, Help;
        public int ArrowSize = 100;              // marimea sagetii jucatorului, in procente
        public int SizeAt, SpotAt, Percent;      // SizeAt: 0 tot monitorul, 1-3 presetari, 4 facuta de mana
        public string MonitorName = "";

        Page page = Page.Home;
        string note = "";
        string hover;
        readonly List<Spot> home = new List<Spot>();
        readonly List<Spot> settings = new List<Spot>();
        readonly List<Spot> ask = new List<Spot>();
        public event EventHandler<ClickedArgs> Clicked;
        public event EventHandler DragStart;

        public MenuView()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            BackColor = Theme.Back;
            home.Add(new Spot("minimap", L, 120, 269, 208));
            home.Add(new Spot("map", 307, 120, 269, 208));
            home.Add(new Spot("auto", L, 346, R - L, 58));
            home.Add(new Spot("monitor", L, 405, R - L, 58));
            home.Add(new Spot("settings", 484, 26, 44, 44));
            home.Add(new Spot("close", 536, 26, 44, 44));
            for (int i = 0; i < 4; i++) settings.Add(new Spot("size" + i, 236 + i * 85, 114, 85, 42));
            for (int i = 0; i < 9; i++) settings.Add(new Spot("spot" + i, 450 + i % 3 * 42, 178 + i / 3 * 24, 42, 24));
            settings.Add(new Spot("wheel0", 376, 272, 100, 42));
            settings.Add(new Spot("wheel1", 476, 272, 100, 42));
            settings.Add(new Spot("ontop", L, 326, R - L, 54));
            settings.Add(new Spot("help", L, 381, R - L, 54));
            settings.Add(new Spot("arrow0", 406, 441, 42, 40));
            settings.Add(new Spot("arrow1", 534, 441, 42, 40));
            settings.Add(new Spot("home", 20, 26, 44, 44));
            settings.Add(new Spot("close", 536, 26, 44, 44));
            ask.Add(new Spot("yes", 120, 290, 170, 58));
            ask.Add(new Spot("no", 310, 290, 170, 58));
            ask.Add(new Spot("hide", 120, 364, 360, 50));   // doar cu modul automat pornit
        }

        public Page Page
        {
            get { return page; }
            set { page = value; hover = null; Cursor = Cursors.Default; Invalidate(); }
        }

        public string Note { set { if (note != value) { note = value; Invalidate(); } } }

        float Zoom { get { return Math.Max(0.1f, Math.Min(Width / W, Height / H)); } }

        List<Spot> Now { get { return page == Page.Confirm ? ask : (page == Page.Settings ? settings : home); } }

        PointF ToPage(Point p)
        {
            float z = Zoom;
            return new PointF((p.X - (Width - W * z) / 2) / z, (p.Y - (Height - H * z) / 2) / z);
        }

        string Hit(Point p)
        {
            PointF q = ToPage(p);
            foreach (Spot b in Now) if (b.Box.Contains(q) && (b.Id != "hide" || Auto)) return b.Id;
            return null;
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            string b = Hit(e.Location);
            if (b == hover) return;
            hover = b;
            Cursor = b == null ? Cursors.Default : Cursors.Hand;
            Invalidate();
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            base.OnMouseLeave(e);
            hover = null; Invalidate();
        }

        // Fereastra se muta tragand de partea de sus.
        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button == MouseButtons.Left && Hit(e.Location) == null && ToPage(e.Location).Y < Top0 && DragStart != null)
                DragStart(this, EventArgs.Empty);
        }

        protected override void OnMouseClick(MouseEventArgs e)
        {
            base.OnMouseClick(e);
            string b = e.Button == MouseButtons.Left ? Hit(e.Location) : null;
            if (b != null && Clicked != null) Clicked(this, new ClickedArgs(b));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            float z = Zoom;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            g.TranslateTransform((Width - W * z) / 2, (Height - H * z) / 2);
            g.ScaleTransform(z, z);
            using (Pen p = new Pen(Theme.Edge, 1)) g.DrawRectangle(p, 0.5f, 0.5f, W - 1, H - 1);

            if (page == Page.Confirm) { DrawConfirm(g); return; }
            Rule(g, 0, W, Top0);
            DrawCross(g);
            if (page == Page.Settings) DrawSettings(g); else DrawHome(g);
        }

        static void Put(Graphics g, string t, float px, FontStyle st, Color c, float x, float y, float h)
        {
            Theme.DrawText(g, t, px, st, c, new RectangleF(x, y, 420, h), StringAlignment.Near);
        }

        static void Rule(Graphics g, float from, float to, float y)
        {
            using (Pen p = new Pen(Theme.Line, 1)) g.DrawLine(p, from, y, to, y);
        }

        Color Ink(string id) { return hover == id ? Theme.Orange : Theme.Text; }

        void DrawCross(Graphics g)
        {
            using (Pen p = new Pen(hover == "close" ? Theme.Orange : Theme.Muted, 1.8f))
            {
                g.DrawLine(p, 551, 41, 565, 55);
                g.DrawLine(p, 565, 41, 551, 55);
            }
        }

        void DrawHome(Graphics g)
        {
            Theme.DrawLogo(g, new RectangleF(22, 14, 68, 68));
            Put(g, "HdR Map", 25, FontStyle.Regular, Theme.Text, 102, 18, 34);
            using (Brush b = new SolidBrush(note.Length == 0 ? Theme.Live : Theme.Orange)) g.FillEllipse(b, 106, 60, 8, 8);
            Put(g, note.Length == 0 ? "WoW is running" : note, 15, FontStyle.Regular, Theme.Muted, 118, 52, 24);

            // Setari: trei linii cu butoane.
            using (Pen p = new Pen(hover == "settings" ? Theme.Orange : Theme.Muted, 1.8f))
            using (Brush b = new SolidBrush(hover == "settings" ? Theme.Orange : Theme.Muted))
                for (int i = 0; i < 3; i++)
                {
                    float y = 41 + i * 7;
                    g.DrawLine(p, 497, y, 515, y);
                    g.FillEllipse(b, (i == 1 ? 507 : 500), y - 3, 6, 6);
                }

            RectangleF a = home[0].Box, m = home[1].Box;
            Theme.DrawBox(g, a, 8, Theme.Card, hover == "minimap" ? Theme.Orange : Theme.Line);
            using (Pen p = new Pen(Theme.Text, 3)) g.DrawEllipse(p, a.X + 24, a.Y + 24, 56, 56);
            Arrow(g, Theme.Text, a.X + 52, a.Y + 52, 0);
            Put(g, "Minimap", 30, FontStyle.Regular, Theme.Text, a.X + 18, a.Y + 126, 38);
            Put(g, "Always live", 16, FontStyle.Regular, Theme.Muted, a.X + 20, a.Y + 164, 24);

            Color face = hover == "map" ? Color.FromArgb(0xFF, 0xB5, 0x70) : Theme.Orange;
            Theme.DrawBox(g, m, 8, face, face);
            using (GraphicsPath p = Theme.Round(new RectangleF(m.X + 24, m.Y + 25, 76, 54), 8))
            using (Pen q = new Pen(Theme.Dark, 3)) g.DrawPath(q, p);
            Arrow(g, Theme.Dark, m.X + 62, m.Y + 52, 45);
            Put(g, "Map", 30, FontStyle.Bold, Theme.Dark, m.X + 18, m.Y + 126, 38);
            Put(g, "Zones and dungeons", 16, FontStyle.Regular, Theme.Dark, m.X + 20, m.Y + 164, 24);

            Put(g, "Open by itself in dungeons", 18, FontStyle.Regular, Ink("auto"), L - 4, 346, 58);
            Switch(g, 375, Auto);
            Rule(g, L, R, 404);
            Put(g, "Show on", 18, FontStyle.Regular, Ink("monitor"), L - 4, 405, 58);
            Theme.DrawText(g, MonitorName, 18, FontStyle.Regular, hover == "monitor" ? Theme.Orange : Theme.Muted,
                new RectangleF(300, 405, R - 296, 58), StringAlignment.Far);
        }

        static void Arrow(Graphics g, Color c, float x, float y, float turn, float size = 1)
        {
            GraphicsState st = g.Save();
            g.TranslateTransform(x, y);
            g.ScaleTransform(size, size);
            g.RotateTransform(turn);
            using (Brush b = new SolidBrush(c))
                g.FillPolygon(b, new PointF[] { new PointF(0, -16), new PointF(10, 13), new PointF(0, 6), new PointF(-10, 13) });
            g.Restore(st);
        }

        static void Switch(Graphics g, float mid, bool on)
        {
            RectangleF r = new RectangleF(R - 48, mid - 13, 48, 26);
            Theme.DrawBox(g, r, 13, on ? Theme.Green : Theme.Edge, on ? Theme.Green : Theme.Edge);
            using (Brush b = new SolidBrush(Color.White)) g.FillEllipse(b, on ? r.Right - 23 : r.Left + 3, r.Top + 3, 20, 20);
        }

        // Butoane lipite, unul ales.
        void Choice(Graphics g, string id, string[] names, int at)
        {
            foreach (Spot s in settings)
            {
                if (!s.Id.StartsWith(id, StringComparison.Ordinal)) continue;
                int i = s.Id[id.Length] - '0';
                bool on = i == at;
                RectangleF r = RectangleF.Inflate(s.Box, -2, 0);
                Theme.DrawBox(g, r, 6, on ? Theme.Orange : Theme.Card, on || hover == s.Id ? Theme.Orange : Theme.Line);
                Theme.DrawText(g, names[i], 16, on ? FontStyle.Bold : FontStyle.Regular, on ? Theme.Dark : Theme.Text, r, StringAlignment.Center);
            }
        }

        void DrawSettings(Graphics g)
        {
            using (Pen p = new Pen(hover == "home" ? Theme.Orange : Theme.Muted, 2))
                g.DrawLines(p, new PointF[] { new PointF(46, 39), new PointF(37, 48), new PointF(46, 57) });
            Put(g, "Settings", 25, FontStyle.Regular, Theme.Text, 68, 26, 44);

            Put(g, "Map size", 18, FontStyle.Regular, Theme.Text, L - 4, 110, 28);
            Put(g, SizeAt == 0 ? "The whole monitor" : (SizeAt == 4 ? "Your own size, " : "") + Percent + "% high", 14,
                FontStyle.Regular, SizeAt == 4 ? Theme.Orange : Theme.Muted, L - 3, 136, 22);
            Choice(g, "size", Sizes, SizeAt);
            Rule(g, L, R, 168);

            Put(g, "Position", 18, FontStyle.Regular, Theme.Text, L - 4, 186, 28);
            Put(g, SizeAt == 0 ? "Used when the map is not full" : (SpotAt < 0 ? "Where you dragged it" : Spots[SpotAt]), 14,
                FontStyle.Regular, SizeAt != 0 && SpotAt < 0 ? Theme.Orange : Theme.Muted, L - 3, 212, 22);
            // Un monitor mic, cu noua locuri.
            Theme.DrawBox(g, new RectangleF(446, 174, 134, 80), 7, Theme.Card, Theme.Edge);
            foreach (Spot s in settings)
            {
                if (!s.Id.StartsWith("spot", StringComparison.Ordinal)) continue;
                bool on = SizeAt != 0 && s.Id[4] - '0' == SpotAt;
                Color c = on || hover == s.Id ? Theme.Orange : Theme.Line;
                Theme.DrawBox(g, RectangleF.Inflate(s.Box, -3, -3), 3, on ? c : Theme.Line, c);
            }
            Rule(g, L, R, 262);

            Put(g, "Mouse wheel", 18, FontStyle.Regular, Theme.Text, L - 4, 268, 28);
            Put(g, WheelResize ? "Ctrl + wheel zooms the map" : "Ctrl + wheel resizes the map", 14, FontStyle.Regular, Theme.Muted, L - 3, 294, 22);
            Choice(g, "wheel", new string[] { "Zoom", "Resize" }, WheelResize ? 1 : 0);
            Rule(g, L, R, 325);

            Put(g, "Keep the map above other windows", 18, FontStyle.Regular, Ink("ontop"), L - 4, 326, 54);
            Switch(g, 353, OnTop);
            Rule(g, L, R, 380);
            Put(g, "Show the keys on the map", 18, FontStyle.Regular, Ink("help"), L - 4, 381, 54);
            Switch(g, 408, Help);
            Rule(g, L, R, 435);
            Put(g, "Arrow size", 18, FontStyle.Regular, Theme.Text, L - 4, 434, 54);
            Arrow(g, Theme.Orange, 372, 463, 0, ArrowSize / 155f);
            Theme.DrawText(g, ArrowSize + "%", 18, FontStyle.Regular, Theme.Text, new RectangleF(448, 441, 86, 40), StringAlignment.Center);
            foreach (Spot b in settings)
            {
                if (!b.Id.StartsWith("arrow", StringComparison.Ordinal)) continue;
                bool more = b.Id == "arrow1", can = more ? ArrowSize < MaxArrow : ArrowSize > MinArrow;
                Theme.DrawBox(g, b.Box, 6, Theme.Card, can && hover == b.Id ? Theme.Orange : Theme.Line);
                float mx = b.Box.X + b.Box.Width / 2, my = b.Box.Y + b.Box.Height / 2;
                using (Pen p = new Pen(can ? Theme.Text : Theme.Edge, 2))
                {
                    g.DrawLine(p, mx - 7, my, mx + 7, my);
                    if (more) g.DrawLine(p, mx, my - 7, mx, my + 7);
                }
            }
        }

        void DrawConfirm(Graphics g)
        {
            Theme.DrawLogo(g, new RectangleF(256, 76, 88, 88));
            Theme.DrawText(g, "Do you want to close the app?", 28, FontStyle.Regular, Theme.Text, new RectangleF(20, 196, 560, 50), StringAlignment.Center);
            foreach (Spot s in ask)
            {
                if (s.Id == "hide")
                {
                    if (!Auto) continue;
                    Theme.DrawBox(g, s.Box, 8, Theme.Card, hover == s.Id ? Theme.Orange : Theme.Line);
                    Theme.DrawText(g, "No, just hide it until a dungeon", 18, FontStyle.Regular, Theme.Text, s.Box, StringAlignment.Center);
                    continue;
                }
                bool yes = s.Id == "yes";
                Theme.DrawBox(g, s.Box, 8, yes ? Theme.Orange : Theme.Card, yes || hover == s.Id ? Theme.Orange : Theme.Line);
                Theme.DrawText(g, yes ? "Yes" : "No", 21, yes ? FontStyle.Bold : FontStyle.Regular, yes ? Theme.Dark : Theme.Text, s.Box, StringAlignment.Center);
            }
            Theme.DrawText(g, "Enter = Yes     Esc = No", 14, FontStyle.Regular, Theme.Muted, new RectangleF(20, 428, 560, 30), StringAlignment.Center);
        }
    }

    // Strat semitransparent folosit doar cand alegi minimapul.
    public class SelectForm : Form
    {
        public Point Center;
        public int Radius;
        public bool Dragging;
        public event EventHandler Done;
        public event EventHandler Cancelled;

        public SelectForm()
        {
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ShowInTaskbar = false;
            BackColor = Color.Black;
            Opacity = 0.5;
            Cursor = Cursors.Cross;
            DoubleBuffered = true;
            KeyPreview = true;
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            Center = e.Location; Radius = 0; Dragging = true; Invalidate();
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (!Dragging) return;
            double dx = e.X - Center.X, dy = e.Y - Center.Y;
            Radius = (int)Math.Round(Math.Sqrt(dx * dx + dy * dy));
            Invalidate();
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            if (!Dragging) return;
            Dragging = false;
            if (Radius >= 8 && Done != null) Done(this, EventArgs.Empty);
            else Invalidate();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            if (e.KeyCode == Keys.Escape && Cancelled != null) Cancelled(this, EventArgs.Empty);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (Font f = Theme.Make(34, FontStyle.Bold))
            using (StringFormat sf = new StringFormat())
            {
                sf.Alignment = StringAlignment.Center;
                sf.LineAlignment = StringAlignment.Center;
                g.DrawString("Click the CENTER of the minimap and drag to its edge\n(Esc = back)",
                    f, Brushes.White, ClientRectangle, sf);
            }
            if (Radius > 0)
            {
                Rectangle r = new Rectangle(Center.X - Radius, Center.Y - Radius, Radius * 2, Radius * 2);
                using (Pen p = new Pen(Theme.Orange, 4)) { g.DrawEllipse(p, r); g.DrawRectangle(p, r); }
            }
        }
    }

    // Ce trimite addonul prin linia de pixeli din coltul stanga-sus al jocului.
    public class Link
    {
        public const int Block = 3, Blocks = 130;
        public bool HasPos, InInstance, Capture, HasFacing, ShownInstance, Big, Stale;
        public int Map, Page, Shown, ShownPage, Seq;
        public int Scan = -1;         // procente, cat timp se salveaza toate dungeon-urile
        public double X, Y, Facing;   // X, Y: 0..1; Facing: grade, spre stanga fata de nord
        public Rectangle Rect;
        public Rectangle LiveRect;           // harta live a altui addon (DungeonJournal), pe ecranul jocului
        public bool Mini;                    // LiveRect spune unde e minimapul, ca sa cautam locul pe plan dupa el
        public double MiniPart;              // raza minimapului fata de inaltimea planului
        public Rectangle MiniRect;
        public int Dungeon, Floor;           // un etaj al dungeon-ului, pe rand, cu inaltimea lui si a etajului de acum, in iarzi
        public double FloorHeight, OwnHeight;
        public int Dead;                     // bossii omorati, cate un bit: bossul 1 e cel mai din stanga din 22
        public int[] Class = new int[4];     // grupul: 0 = nu se vede, altfel ID-ul clasei
        public double[] PX = new double[4], PY = new double[4];
        int[] w; int pos;

        int Get(int n)
        {
            int v = 0;
            for (int i = 0; i < n; i++, pos++) v = v * 2 + ((w[pos / 16] >> (15 - pos % 16)) & 1);
            return v;
        }

        public static string KeyOf(bool instance, int map, int page) { return instance ? "i" + map + "-" + page : "m" + map; }
        // Numarul sub care e pastrat planul cu pozitie exacta al unui etaj, ca PlanId din addon (FNV-1a).
        public static int PlanId(int dungeon, int page)
        {
            uint h = 2166136261;
            foreach (char c in "plan|" + dungeon + "|" + page) { h ^= c; h = (uint)((ulong)h * 16777619 & 0xFFFFFFFF); }
            return 32768 + (int)(h % 32767);
        }
        public string ShownKey { get { return KeyOf(ShownInstance, Shown, ShownPage); } }

        public static Link Read(Bitmap b)
        {
            int[] w = new int[24];
            // Primele doua blocuri arata cum se vad "stins" si "aprins" pe ecranul asta; linia e aproape neagra.
            Color lo = b.GetPixel(1, 0), hi = b.GetPixel(Block + 1, 0);
            if (hi.R - lo.R < 6 || hi.G - lo.G < 6 || hi.B - lo.B < 6) return null;
            for (int i = 0; i < 384; i++)
            {
                Color c = b.GetPixel((i / 3 + 2) * Block + 1, 0);
                int v = i % 3 == 0 ? 2 * c.R - lo.R - hi.R : (i % 3 == 1 ? 2 * c.G - lo.G - hi.G : 2 * c.B - lo.B - hi.B);
                if (v >= 0) w[i / 16] |= 1 << (15 - i % 16);
            }
            int sum = 7;
            for (int i = 0; i < 23; i++) sum = (sum * 31 + w[i]) & 0xFFFF;
            if (sum != w[23]) return null;
            Link l = new Link(); l.w = w;
            if (l.Get(12) != 0xA5C || l.Get(4) != 5) return null;
            int f = l.Get(8);
            l.HasPos = (f & 1) != 0; l.InInstance = (f & 2) != 0; l.Capture = (f & 4) != 0; l.HasFacing = (f & 8) != 0;
            l.ShownInstance = (f & 32) != 0; l.Big = (f & 128) != 0;
            l.Map = l.Get(16); l.Page = l.Get(5); l.X = l.Get(16) / 65535.0; l.Y = l.Get(16) / 65535.0;
            int turn = l.Get(10); l.Facing = turn * 360.0 / 1024;
            if ((f & 64) != 0) { l.Scan = turn; l.HasFacing = false; }
            else if (l.Page == 31 && turn == 1) l.Stale = true;
            l.Shown = l.Get(16); l.ShownPage = l.Get(5);
            int x = l.Get(13), y = l.Get(13), ww = l.Get(13), hh = l.Get(13);
            l.Rect = new Rectangle(x, y, ww, hh); l.Seq = l.Get(8);
            for (int i = 0; i < 4; i++) { l.Class[i] = l.Get(4); l.PX[i] = l.Get(16) / 65535.0; l.PY[i] = l.Get(16) / 65535.0; }
            int lx = l.Get(13), ly = l.Get(13), lw = l.Get(13), lh = l.Get(13);
            l.LiveRect = new Rectangle(lx, ly, lw, lh);
            int kind = l.Get(4);
            if ((kind & 8) != 0) { if (!l.Capture) l.Dead = (l.Shown << 5 | l.ShownPage) << 1 | (kind & 4) >> 2; kind &= 3; }
            if (kind == 3 && !l.Capture) { l.Dungeon = x; l.Floor = y; l.FloorHeight = ww / 2.0; l.OwnHeight = hh / 2.0; }
            if (kind == 1 || kind == 3)
            {
                l.Mini = true; l.MiniPart = lw / 2000.0; l.MiniRect = new Rectangle(lx - lh / 2, ly - lh / 2, lh, lh);
                l.LiveRect = Rectangle.Empty;
            }
            return l;
        }
    }

    // Bossii si intrarile fiecarui plan, din HdRMap/Dungeons.lua (tools/build_bosses.py), pe o foaie de 1002 x 668.
    public class Floor
    {
        public class Boss { public int N; public float X, Y, TextX, TextY; public string Name; }
        public int Dungeon, Page;
        public string Title;
        public PointF[] Doors;
        public Boss[] Bosses;
        static Dictionary<string, Floor> all;

        // Planul al carui nume de imagine e acesta, sau null.
        public static Floor Of(string key)
        {
            if (all == null) Read();
            Floor f;
            return key != null && all.TryGetValue(key, out f) ? f : null;
        }
        static void Read()
        {
            CultureInfo inv = CultureInfo.InvariantCulture;
            all = new Dictionary<string, Floor>();
            string[] rows = Data.Replace("\r", "").Split('\n');
            Dictionary<int, int> floors = new Dictionary<int, int>();
            foreach (string row in rows) { int d = int.Parse(row.Substring(0, row.IndexOf('|')), inv); int n; floors.TryGetValue(d, out n); floors[d] = n + 1; }
            foreach (string row in rows)
            {
                string[] a = row.Split('|');
                Floor f = new Floor();
                f.Dungeon = int.Parse(a[0], inv); f.Page = int.Parse(a[1], inv);
                f.Title = a[2] + (a[3] != a[2] ? " - " + a[3] : "") + (floors[f.Dungeon] > 1 ? "  (" + f.Page + "/" + floors[f.Dungeon] + ")" : "");
                List<PointF> doors = new List<PointF>();
                foreach (string t in a[4].Split(new char[] { ';' }, StringSplitOptions.RemoveEmptyEntries)) { string[] q = t.Split(','); doors.Add(new PointF(float.Parse(q[0], inv), float.Parse(q[1], inv))); }
                List<Boss> bosses = new List<Boss>();
                foreach (string t in a[5].Split(new char[] { ';' }, StringSplitOptions.RemoveEmptyEntries))
                {
                    string[] q = t.Split(new char[] { ',' }, 6);
                    Boss b = new Boss();
                    b.N = int.Parse(q[0], inv); b.X = float.Parse(q[1], inv); b.Y = float.Parse(q[2], inv); b.TextX = float.Parse(q[3], inv); b.TextY = float.Parse(q[4], inv); b.Name = q[5];
                    bosses.Add(b);
                }
                f.Doors = doors.ToArray(); f.Bosses = bosses.ToArray();
                all[Link.KeyOf(true, f.Dungeon, f.Page)] = f;
                all[Link.KeyOf(true, Link.PlanId(f.Dungeon, f.Page), 31)] = f;
            }
        }
        const string Data = /*bosses*/@"33|1|Shadowfang Keep|The Courtyard|697,401|1,663,475,663,496,Rethilgore;3,275,391,275,412,Commander Springvale;8,279,335,279,314,Razorclaw the Butcher
33|2|Shadowfang Keep|Dining Hall||2,295,536,295,558,Baron Silverlaine
33|3|Shadowfang Keep|The Vacant Den||
33|4|Shadowfang Keep|Lower Observatory||5,575,289,575,310,Fenrus the Devourer
33|5|Shadowfang Keep|Upper Observatory||
33|6|Shadowfang Keep|Lord Godfrey's Chamber||6,592,356,592,377,Wolf Master Nandos;7,640,134,640,155,Archmage Arugal
33|7|Shadowfang Keep|The Wall Walk||4,552,515,552,536,Odo the Blindwatcher
34|1|The Stockade|The Stockade|500,535|1,503,139,503,160,Targorr the Dread;2,220,170,220,191,Dextren Ward;3,693,207,693,228,Kam Deepfury;4,783,305,783,326,Hamhock;5,859,341,859,362,Bazil Thredd
36|1|The Deadmines|The Deadmines|290,67|1,387,407,387,428,Rhahk'Zor;2,503,580,503,601,Sneed's Shredder / Sneed
36|2|The Deadmines|Ironclad Cove||3,119,488,119,509,Gilnid;4,562,177,562,198,Mr. Smite;5,669,270,669,292,Cookie;6,632,260,632,238,Captain Greenskin;7,607,306,607,328,Edwin VanCleef
43|1|Wailing Caverns|Wailing Caverns|456,378|1,307,287,307,266,Lady Anacondra;2,156,391,156,412,Lord Cobrahn;3,858,190,858,211,Lord Pythas;4,258,298,258,319,Kresh;5,565,317,565,296,Verdan the Everliving;6,627,356,627,377,Lord Serpentis;7,932,533,932,554,Skum;8,346,92,346,113,Mutanus the Devourer
47|1|Razorfen Kraul|Razorfen Kraul|705,556|1,650,281,650,302,Roogug;2,881,276,881,298,Death Speaker Jargba;3,810,364,810,385,Aggem Thorncurse;4,570,199,570,220,Overlord Ramtusk;5,265,217,265,238,Charlga Razorflank;6,112,483,123,504,Agathelos the Raging
48|1|Blackfathom Deeps|The Pool of Ask'Ar|458,77|1,330,402,330,423,Ghamoo-ra;2,101,240,101,262,Lady Sarevess;3,524,368,524,389,Gelihast;8,582,606,582,627,Lorgus Jett
48|2|Blackfathom Deeps|Moonshrine Sanctum||4,400,501,400,522,Baron Aquanis;5,520,545,520,566,Twilight Lord Kelris;7,858,579,858,600,Aku'mai
48|3|Blackfathom Deeps|The Forgotten Pool||6,608,208,608,229,Old Serra'kis
70|1|Uldaman|Hall of the Keepers|677,484|1,543,482,543,503,Revelosh;2,586,615,586,594,The Lost Dwarves;3,374,494,374,515,Ironaya;4,288,413,288,434,Obsidian Sentinel;5,475,272,475,293,Ancient Stone Keeper;6,258,241,258,262,Galgann Firehammer;7,213,166,213,186,Grimlok
70|2|Uldaman|Khaz'Goroth's Seat||8,555,338,555,359,Archaedas
90|1|Gnomeregan|The Hall of Gears|646,183|1,780,448,780,469,Grubbis
90|2|Gnomeregan|The Dormitory||2,838,352,838,373,Viscous Fallout;3,249,454,249,475,Electrocutioner 6000
90|3|Gnomeregan|Launch Bay|867,321|4,439,578,439,599,Crowd Pummeler 9-60
90|4|Gnomeregan|Tinkers' Court||5,314,200,314,221,Mekgineer Thermaplugg
109|1|The Temple of Atal'Hakkar|The Temple of Atal'Hakkar|501,78|1,762,247,762,268,Jammal'an the Prophet;2,244,307,244,328,Avatar of Hakkar;3,687,584,687,605,Shade of Eranikus;4,501,323,501,344,Atal'alarion;5,458,268,438,289,Dreamscythe;6,489,241,489,220,Weaver;7,494,560,494,539,Morphaz;8,494,598,494,619,Hazzas
129|1|Razorfen Downs|Razorfen Downs|245,127|1,595,227,595,248,Tuten'kash;2,860,305,860,326,Mordresh Fire Eye;3,386,302,386,323,Glutton;4,451,394,451,416,Amnennar the Coldbringer;5,470,149,470,170,Plaguemaw the Rotting
189|1|Scarlet Monastery|Graveyard|835,548|1,717,394,717,415,Interrogator Vishas;2,244,339,244,360,Bloodmage Thalnos
189|2|Scarlet Monastery|Library|137,163|3,309,586,309,608,Houndmaster Loksey;4,834,498,834,519,Arcanist Doan
189|3|Scarlet Monastery|Armory|625,630|5,788,72,788,93,Herod
189|4|Scarlet Monastery|Cathedral|618,608|6,555,174,555,153,High Inquisitor Fairbanks;7,492,182,492,202,Scarlet Commander Mograine;8,491,113,491,92,High Inquisitor Whitemane
209|1|Zul'Farrak|Zul'Farrak|566,592|1,692,171,692,192,Antu'sul;2,555,198,555,177,Theka the Martyr;3,441,101,441,80,Witch Doctor Zum'rah;4,290,104,290,83,Nekrum Gutchewer;5,323,123,323,144,Shadowpriest Sezz'ziz;6,296,278,296,299,Hydromancer Velratha;7,276,246,276,225,Gahz'rilla;8,439,236,439,256,Chief Ukorz Sandscalp;9,236,122,216,102,Sergeant Bly
229|1|Blackrock Spire|Tazz'Alor||1,535,346,535,325,War Master Voone;15,518,380,518,401,Mor Grayhoof
229|2|Blackrock Spire|Skitterweb Tunnels||2,557,481,557,460,Shadow Hunter Vosh'gajin;3,651,497,651,518,Mother Smolderweb
229|3|Blackrock Spire|Hordemar City||4,352,370,352,391,Highlord Omokk
229|4|Blackrock Spire|Hall of Blackhand|369,282|5,456,372,456,393,Urok Doomhowl
229|5|Blackrock Spire|Halycon's Lair||6,549,560,549,581,Quartermaster Zigris;7,394,565,394,586,Halycon;8,396,527,396,506,Gizrul the Slavener
229|6|Blackrock Spire|Chamber of Battle|303,144|9,561,370,561,390,Overlord Wyrmthalak;10,304,181,304,202,Pyroguard Emberseer;11,385,250,385,271,Solakar Flamewreath
229|7|Blackrock Spire|Upper Blackrock Spire||12,485,170,485,191,Warchief Rend Blackhand;13,638,245,638,266,The Beast;14,335,303,335,324,General Drakkisath;16,620,315,620,336,Lord Valthalak
230|1|Blackrock Depths|Detention Block|334,527|1,476,624,476,603,High Interrogator Gerstahn;2,557,448,557,469,Lord Roccor;3,490,395,490,374,Houndmaster Grebmar;4,493,449,425,428,Ring of Law;5,241,345,241,366,Bael'Gar;6,562,209,562,230,Lord Incendius;7,615,161,615,140,Fineous Darkvire;21,518,420,558,399,Theldren
230|2|Blackrock Depths|Shadowforge City||8,543,645,543,624,Pyromancer Loregrain;9,600,437,620,416,Warder Stilgiss;10,507,471,507,492,Hurley Blackbreath;11,534,434,554,455,Phalanx;12,482,423,422,402,Ribbly Screwspigot;13,509,397,509,376,Plugger Spazzring;14,370,434,267,434,Golem Lord Argelmach;15,366,564,366,585,General Angerforge;16,539,326,539,305,Ambassador Flamelash;17,539,166,539,187,The Seven;18,819,79,819,100,Magmus;19,934,97,934,118,Emperor Dagran Thaurissan;20,933,59,933,38,Princess Moira Bronzebeard;22,620,470,620,490,The Vault
249|1|Onyxia's Lair|Onyxia's Lair|340,140|1,681,214,681,235,Onyxia
289|1|Scholomance|The Reliquary|317,250|
289|2|Scholomance|Chamber of Summoning||1,459,49,459,70,Kirtonos the Herald;3,320,344,320,323,Rattlegore;4,417,321,417,300,Marduk Blackpool;5,452,335,472,356,Vectus;15,358,348,358,369,Death Knight Darkreaver
289|3|Scholomance|The Upper Study||2,444,83,444,104,Jandice Barov;7,637,548,637,569,Instructor Malicia;8,877,303,877,324,Doctor Theolen Krastinov;9,629,66,629,87,Lorekeeper Polkelt
289|4|Scholomance|Headmaster's Study||6,296,578,296,599,Ras Frostwhisper;10,559,341,559,362,The Ravenian;11,724,203,724,224,Lord Alexei Barov;12,554,42,554,63,Lady Illucia Barov;13,566,199,566,220,Darkmaster Gandling;14,295,538,295,517,Kormok
309|1|Zul'Gurub|Zul'Gurub|291,323|1,366,525,366,546,High Priestess Jeklik;2,541,385,541,406,High Priest Venoxis;3,472,543,472,564,High Priestess Mar'li;4,658,458,658,480,Bloodlord Mandokir;5,599,305,599,326,Edge of Madness;6,572,209,572,230,Gahz'ranka;7,697,209,697,188,High Priest Thekal;8,470,134,470,155,High Priestess Arlokk;9,310,111,310,132,Jin'do the Hexxer;10,510,256,510,277,Hakkar
329|1|Stratholme|Crusader's Square|668,579|1,559,457,559,478,Postmaster Malown;2,606,209,606,230,Hearthsinger Forresten;3,731,129,731,150,The Unforgiven;4,501,119,501,140,Timmy the Cruel;5,305,268,305,288,Malor the Zealous;6,36,335,36,314,Cannon Master Willey;7,272,502,272,481,Archivist Galford;8,207,528,207,507,Balnazzar;15,202,566,202,587,Jarien and Sothos;16,130,338,130,359,Crimson Hammersmith
329|2|Stratholme|The Gauntlet|661,605|9,565,313,565,334,Nerub'enkan;10,751,312,751,291,Baroness Anastari;11,683,133,683,154,Maleki the Pallid;12,568,108,568,129,Magistrate Barthilas;13,457,133,457,112,Ramstein the Gorger;14,373,133,373,154,Baron Rivendare;17,741,348,741,370,Black Guard Swordsmith
349|1|Maraudon|Caverns of Maraudon|622,186|1,348,72,348,92,Noxxion;2,162,227,162,248,Razorlash;3,377,464,377,485,Lord Vyletongue;6,511,355,511,376,Tinkerer Gizlock
349|2|Maraudon|Zaetar's Grave||4,245,96,245,117,Celebras the Cursed;5,406,322,406,343,Landslide;7,333,515,333,494,Rotgrip;8,242,523,242,544,Princess Theradras
389|1|Ragefire Chasm|Ragefire Chasm|612,47|1,562,254,562,275,Oggleflint;2,411,386,411,407,Taragaman the Hungerer;3,330,565,330,544,Jergosh the Invoker;4,416,576,416,597,Bazzalan
409|1|Molten Core|Molten Core|263,149|1,653,240,653,261,Lucifron;2,705,126,705,146,Magmadar;3,329,321,329,342,Gehennas;4,291,494,291,515,Garr;5,530,570,530,591,Shazzrah;6,674,440,674,461,Baron Geddon;7,830,556,830,577,Sulfuron Harbinger;8,687,404,687,383,Golemagg the Incinerator;9,843,436,843,457,Majordomo Executus;10,563,357,563,378,Ragnaros
429|1|Dire Maul|Warpwood Quarter|72,260|1,785,300,785,321,Pusillin;2,436,359,436,380,Zevrim Thornhoof
429|2|Dire Maul|The Shrine of Eldretharr||3,563,445,563,424,Hydrospawn;4,573,481,573,502,Lethtendris;5,550,178,550,157,Alzzin the Wildshaper;18,585,194,585,215,Isalien
429|3|Dire Maul|Capital Gardens|933,479|6,332,354,332,375,Tendris Warpwood;7,202,543,202,564,Illyanna Ravenoak
429|4|Dire Maul|Court of the Highborne||8,294,292,294,313,Magister Kalendris
429|5|Dire Maul|Prison of Immol'Thar||9,357,368,357,346,Immol'thar;10,600,157,600,178,Prince Tortheldrin;19,345,404,345,424,Lord Hel'nurath
429|6|Dire Maul|Gordok Commons|720,605|11,700,502,700,523,Guard Mol'dar;12,621,439,621,460,Stomper Kreeg;13,494,545,494,566,Guard Fengus;14,278,393,278,414,Guard Slip'kik;15,319,332,319,353,Captain Kromcrush;16,299,163,299,142,Cho'Rush the Observer;17,333,180,333,201,King Gordok
469|1|Blackwing Lair|Blackwing Lair 1|532,566|1,489,356,489,377,Razorgore the Untamed;2,344,180,344,201,Vaelastrasz the Corrupt
469|2|Blackwing Lair|Blackwing Lair 2||
469|3|Blackwing Lair|Blackwing Lair 3||3,487,385,487,406,Broodlord Lashlayer;4,315,169,315,190,Firemaw;5,424,53,424,74,Ebonroc
469|4|Blackwing Lair|Blackwing Lair 4||6,403,314,403,336,Flamegor;7,401,480,401,501,Chromaggus;8,705,484,705,505,Nefarian
509|1|Ruins of Ahn'Qiraj|Ruins of Ahn'Qiraj|611,74|1,561,236,561,257,Kurinnaxx;2,572,358,572,378,General Rajaxx;3,309,244,309,265,Moam;4,718,400,718,421,Buru the Gorger;5,606,593,606,614,Ayamiss the Hunter;6,401,503,401,524,Ossirian the Unscarred
531|1|Temple of Ahn'Qiraj|Temple of Ahn'Qiraj 1||2,285,332,285,353,Silithid Royalty;3,443,225,443,246,Battleguard Sartura;4,620,154,620,175,Fankriss the Unyielding;5,717,123,717,144,Viscidus;6,440,315,440,336,Princess Huhuran;7,608,466,608,487,Twin Emperors;8,303,547,303,568,Ouro
531|2|Temple of Ahn'Qiraj|Temple of Ahn'Qiraj 2|525,184|1,446,302,446,323,The Prophet Skeram
531|3|Temple of Ahn'Qiraj|Temple of Ahn'Qiraj 3||9,572,422,572,444,C'thun
533|1|Naxxramas|Construct Quarter||10,542,282,542,303,Patchwerk;11,614,332,614,353,Grobbulus;12,473,305,473,284,Gluth;13,267,99,267,120,Thaddius
533|2|Naxxramas|Arachnid Quarter||1,308,274,308,295,Anub'Rekhan;2,440,240,440,262,Grand Widow Faerlina;3,714,103,714,124,Maexxna
533|3|Naxxramas|Military Quarter||4,427,318,427,339,Instructor Razuvious;5,669,412,669,433,Gothik the Harvester;6,302,513,302,534,The Four Horsemen
533|4|Naxxramas|Plague Quarter||7,332,383,332,404,Noth the Plaguebringer;8,519,285,519,306,Heigan the Unclean;9,762,190,762,211,Loatheb
533|5|Naxxramas|Hub|535,332|
533|6|Naxxramas|Frostwyrm Lair||14,566,451,566,472,Sapphiron;15,377,107,377,128,Kel'Thuzad
2959|1|City of Dalaran|City of Dalaran||3,573,445,573,466,Arcane Anomaly;4,594,291,594,312,Arcanic Enigma;5,549,275,549,254,Unstable Sentinel;6,520,348,520,369,Fel Ancient;7,492,436,492,415,Mana Devourer;8,462,231,462,210,Shade of the Archmage
2959|2|City of Dalaran|The Underbelly|188,559|1,538,342,538,363,Atrexis the Grave Knight;2,687,117,687,138,Lyn the Ignored
2970|1|The Drowned City|The Drowned City|753,323|1,656,356,656,377,Zul'Alai;2,505,446,505,467,Var'Taka;3,538,255,538,276,Captain Dreadrise;4,390,352,390,373,Deathless Marrow;5,590,423,610,444,Primeval Elemental;6,284,354,284,333,Min'Loth the Serpent
2974|1|Blackmaw Hold|Blackmaw Grove|296,410|1,448,446,448,467,Impaan the Imprisoner;3,594,385,594,406,Bonesnout the Unbroken
2974|2|Blackmaw Hold|Festering Grotto||2,162,216,162,237,Withermaw
2974|3|Blackmaw Hold|Fallen Grove||6,722,639,722,618,Unbound Spirit
2974|4|Blackmaw Hold|Burrow||5,792,408,792,429,Blackmaw Behemoth
2974|5|Blackmaw Hold|Elders' Cavern||4,623,153,623,174,Elder Shaman Bloodmane
2974|6|Blackmaw Hold|Forbidden Magic||7,476,254,476,275,Varrox Bleakhoof
2981|1|Hyjal Summit|Hyjal Summit|172,316|1,337,320,337,341,Bandalar;2,571,314,571,335,Ancient of Decay;3,748,319,748,340,Time-Lost Battalion;4,929,317,914,296,Sylvestris Dusksong;5,438,148,438,169,Old Gloomlurker;8,257,477,257,498,Anara Chillwind;9,175,648,175,627,Elder Minderel;10,55,622,55,601,Tracker Stillwind
2981|2|Hyjal Summit|The Undergrove||6,354,220,354,241,Gharalis the Abyssal;7,781,491,781,512,Kathris the Haunted
2981|3|Hyjal Summit|Emerald Antechamber||11,486,293,486,272,Council of Thorns;12,393,288,373,309,Nythus the Dreambound
2981|4|Hyjal Summit|Dreambound Pinnacle||13,502,365,502,386,The Wild King
2994|1|Alcaz Prison|Alcaz Prison|648,257|1,321,252,321,273,Tidemistress Ca'zass;2,544,522,544,543,Overseer Wrex;3,311,537,311,558,Blazeroar;4,418,285,418,306,Katerina the Cleaner;5,660,156,660,177,The Questioner
2998|1|Excavation Site: Wetlands|Excavation Site: Wetlands|862,190|1,544,272,544,293,Saltspine;2,335,317,335,338,Shadetooth;3,120,258,120,279,Highland Horror;4,353,428,353,449,Relic Guardian
2999|1|Ruins of Lordaeron|Ruins of Lordaeron|602,168|1,686,273,686,294,Witherfang;2,582,453,582,474,The Baron;3,387,419,387,440,Viktor the Vile;4,417,345,417,324,The Abandoned;5,411,246,411,267,Bjork;6,468,406,468,385,Rath'mael
3001|1|Shaper's Terrace|Shaper's Terrace|102,259|1,219,421,219,442,Cinder;2,189,151,189,172,Snowtalon;3,236,291,236,312,Titanosaur;4,615,271,615,292,Izha'Rel and Tor'Rel;5,521,229,521,250,Vitrix;6,784,396,784,417,Direhorn Matriarch;7,617,462,617,483,Thunderhoof;8,432,432,432,453,Venomridge;9,462,410,462,389,Bolt;10,697,381,697,360,Nanaya
3039|1|Krol'dok Stronghold|Krol'dok Stronghold|239,510|1,319,474,319,453,Slavecrusher Grox;2,424,462,545,462,Twilight Commander Zarmok;3,613,366,613,387,War Handler Ashka;4,655,328,655,349,Tunk;5,438,331,438,310,Zalfan Moonshadow;6,391,377,391,398,Nar'gurk;7,598,304,598,283,Bossman Toof;8,663,128,663,149,Overlord Mugg
3052|1|The Barrow Deeps|The Barrow Deeps|148,117|1,402,314,402,335,Chillhowl;2,529,498,529,519,Elder Tangleclaw;3,381,114,381,93,Khalith the Dreadspinner;4,240,213,240,234,Well of Sorrow;5,501,307,501,328,Amethrax;6,564,223,564,244,Del'lynar Songwood;7,571,417,571,438,Ravus and Darlissa;8,730,195,730,216,Sonya Darkhallow;9,730,45,730,66,Umbrinoth
3065|1|Hall of Thanes|The Hall of Thanes|494,599|1,489,476,489,497,Faldrim Anvilmar;2,634,390,634,411,Magmatus;3,492,409,492,430,Plunder;4,489,249,489,270,Durgen Dirgehammer"/*end of bosses*/;
    }

    // Unde e jucatorul, dupa minimapul de pe ecran. In dungeonurile noi planul nostru e facut din aceleasi imagini ca minimapul,
    // deci bucata din minimap se cauta pe plan (corelatie normalizata, de la mic la mare). Jucatorul e in centrul minimapului.
    public class MiniFind
    {
        public class Spot { public double X, Y, Score, Second;  public bool Weak; }   // X, Y: 0..1 pe plan; Second: cat de bun e urmatorul loc

        // O imagine in trei canale; W: cat de mult conteaza fiecare pixel.
        class Pic
        {
            public int w, h; public float[] c, k;
            public Pic(int w, int h) { this.w = w; this.h = h; c = new float[w * h * 3]; k = new float[w * h]; }
        }

        static Pic FromBitmap(Bitmap b)
        {
            Pic p = new Pic(b.Width, b.Height);
            BitmapData d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
            byte[] row = new byte[b.Width * 4];
            for (int y = 0, n = 0; y < p.h; y++)
            {
                System.Runtime.InteropServices.Marshal.Copy(new IntPtr(d.Scan0.ToInt64() + (long)y * d.Stride), row, 0, row.Length);
                for (int x = 0; x < p.w; x++, n++)
                {
                    p.c[n * 3] = row[x * 4]; p.c[n * 3 + 1] = row[x * 4 + 1]; p.c[n * 3 + 2] = row[x * 4 + 2];
                    p.k[n] = 1;
                }
            }
            b.UnlockBits(d);
            return p;
        }

        // Partea [x0, x1) x [y0, y1) din s, adusa la w x h prin medie.
        static Pic Shrink(Pic s, double x0, double y0, double x1, double y1, int w, int h)
        {
            Pic o = new Pic(w, h);
            double fx = (x1 - x0) / w, fy = (y1 - y0) / h;
            for (int y = 0, n = 0; y < h; y++)
                for (int x = 0; x < w; x++, n++)
                {
                    double l = x0 + x * fx, t = y0 + y * fy, r = l + fx, d = t + fy;
                    if (fx < 1) { l = (l + r) / 2 - 0.5; r = l + 1; }
                    if (fy < 1) { t = (t + d) / 2 - 0.5; d = t + 1; }
                    double a = 0, b = 0, c = 0, k = 0, all = 0;
                    for (int j = (int)Math.Floor(t); j < d; j++)
                    {
                        double v = Math.Min(d, j + 1) - Math.Max(t, j);
                        if (v <= 1e-9) continue;
                        for (int i = (int)Math.Floor(l); i < r; i++)
                        {
                            double u = (Math.Min(r, i + 1) - Math.Max(l, i)) * v;
                            if (u <= 1e-9) continue;
                            all += u;
                            if (i < 0 || j < 0 || i >= s.w || j >= s.h) continue;
                            int q = j * s.w + i;
                            double e = u * s.k[q];
                            k += e; a += e * s.c[q * 3]; b += e * s.c[q * 3 + 1]; c += e * s.c[q * 3 + 2];
                        }
                    }
                    if (k > 0) { o.c[n * 3] = (float)(a / k); o.c[n * 3 + 1] = (float)(b / k); o.c[n * 3 + 2] = (float)(c / k); }
                    o.k[n] = all > 0 ? (float)(k / all) : 0;
                }
            return o;
        }

        // Un desen al etajului, si la marimile folosite, dupa inaltime.
        class Layer { public Pic plan; public int kind; public readonly Dictionary<int, Pic> plans = new Dictionary<int, Pic>(); }
        Layer[] layers = new Layer[0];
        Layer on;                                // desenul in care cautam
        int at;                                  // desenul pe care ne-am gasit ultima data
        // side: cate desene sunt pe un rand al imaginii. Dungeonurile vechi au pe plan o harta desenata, deci addonul arata separat ce se
        // vede pe minimap acolo: la cateva inaltimi, unul langa altul (1, 4 sau 9).
        public void SetPlan(Bitmap b, int side)
        {
            List<Layer> all = new List<Layer>();
            Pic whole = FromBitmap(b);
            for (int i = 0; i < side * side; i++)
            {
                double w = (double)b.Width / side, h = (double)b.Height / side, x = w * (i % side), y = h * (i / side);
                Layer l = new Layer();
                l.plan = side == 1 ? whole : Shrink(whole, x, y, x + w, y + h, (int)w, (int)h);
                if (side > 1 && Flat(l.plan)) continue;
                Darken(l.plan); all.Add(l);
                int dark = 0;
                for (int n = 0; n < l.plan.c.Length; n += 3) if (l.plan.c[n] + l.plan.c[n + 1] + l.plan.c[n + 2] < 30) dark++;
                l.kind = dark * 3 < l.plan.c.Length * 0.2 ? 0 : 1;
            }
            layers = all.ToArray(); on = layers.Length > 0 ? layers[0] : null; at = 0; ratio = 0; miss = 0;
        }

        // Un loc gol din imagine.
        static bool Flat(Pic p)
        {
            for (int n = 0; n < p.w * p.h; n += 37) for (int z = 0; z < 3; z++) if (Math.Abs(p.c[n * 3 + z] - p.c[z]) > 12) return false;
            return true;
        }

        // In cladiri minimapul e negru in jurul camerelor; pe planurile lor acolo e o culoare uniforma.
        static void Darken(Pic p)
        {
            Dictionary<int, int> seen = new Dictionary<int, int>();
            int all = 0, top = 0, back = 0;
            for (int y = 0; y < p.h; y += 2)
                for (int x = 0; x < p.w; x += (y < p.h / 20 || y > p.h * 19 / 20) ? 2 : p.w - 1)
                {
                    int n = (y * p.w + x) * 3, v = ((int)p.c[n] / 6) << 16 | ((int)p.c[n + 1] / 6) << 8 | (int)p.c[n + 2] / 6, was;
                    seen.TryGetValue(v, out was); seen[v] = was + 1; all++;
                    if (was + 1 > top) { top = was + 1; back = v; }
                }
            if (top < all * 0.4) return;
            float a = (back >> 16) * 6 + 3, b = (back >> 8 & 255) * 6 + 3, c = (back & 255) * 6 + 3;
            if (a + b + c < 60) return;
            for (int n = 0; n < p.c.Length; n += 3)
                if (Math.Abs(p.c[n] - a) < 9 && Math.Abs(p.c[n + 1] - b) < 9 && Math.Abs(p.c[n + 2] - c) < 9) p.c[n] = p.c[n + 1] = p.c[n + 2] = 0;
        }

        // Planul cu h pixeli pe inaltime si o margine neagra, ca jucatorul poate sta la marginea lui.
        Pic Plan(int h, int pad, out int wide)
        {
            Pic plan = on.plan;
            Dictionary<int, Pic> plans = on.plans;
            wide = (int)Math.Round((double)plan.w / plan.h * h);
            Pic p;
            int key = h * 1000 + pad;
            if (plans.TryGetValue(key, out p)) return p;
            if (plans.Count > 24) plans.Clear();
            Pic s = Shrink(plan, 0, 0, plan.w, plan.h, wide, h);
            p = new Pic(wide + 2 * pad, h + 2 * pad);
            for (int y = 0; y < h; y++) Array.Copy(s.c, y * wide * 3, p.c, ((y + pad) * p.w + pad) * 3, wide * 3);
            plans[key] = p;
            return p;
        }

        // Ce nu e harta: marginea rotunda, sageata din mijloc, punctele colorate (mobi, grup), butonul de zi si noapte.
        Pic Clean(Pic m)
        {
            double r = m.w / 2.0;
            bool[] dot = new bool[m.w * m.h], white = new bool[m.w * m.h];
            int dots = 0, whites = 0, disk = 0;
            for (int y = 0, n = 0; y < m.h; y++)
                for (int x = 0; x < m.w; x++, n++)
                {
                    double dx = (x + 0.5 - r) / r, dy = (y + 0.5 - r) / r, far = dx * dx + dy * dy;
                    if (far > 0.84 * 0.84 || far < 0.11 * 0.11 || (dx - 0.58) * (dx - 0.58) + (dy + 0.86) * (dy + 0.86) < 0.07) { m.k[n] = 0; continue; }
                    disk++;
                    float hi = Math.Max(m.c[n * 3], Math.Max(m.c[n * 3 + 1], m.c[n * 3 + 2])), lo = Math.Min(m.c[n * 3], Math.Min(m.c[n * 3 + 1], m.c[n * 3 + 2]));
                    if (hi > 90 && hi - lo > 0.74f * hi) { dot[n] = true; dots++; }
                    else if (hi > 200) { white[n] = true; whites++; }
                }
            bool useDots = dots < disk * 0.4, useWhites = whites < disk * 0.15;   // altfel asa arata locul (lava, zapada)
            int g = Math.Max(1, (int)(r / 60));
            for (int y = 0, n = 0; y < m.h; y++)
                for (int x = 0; x < m.w; x++, n++)
                    if (dot[n] && useDots || white[n] && useWhites)
                        for (int j = Math.Max(0, y - g); j <= Math.Min(m.h - 1, y + g); j++)
                            for (int i = Math.Max(0, x - g); i <= Math.Min(m.w - 1, x + g); i++) m.k[j * m.w + i] = 0;
            int lit = 0, seen = 0, none = 0;
            for (int n = 0; n < m.w * m.h; n++)
                if (m.k[n] > 0) { seen++; if (Math.Max(m.c[n * 3], Math.Max(m.c[n * 3 + 1], m.c[n * 3 + 2])) > 34) lit++; else if (Math.Max(m.c[n * 3], Math.Max(m.c[n * 3 + 1], m.c[n * 3 + 2])) < 16) none++; }
            black = seen == 0 ? 1 : (double)none / seen;
            filled = seen == 0 ? 0 : (double)lit / seen;
            return m;
        }

        // Ce se compara la o marime: pixelii buni, centrati pe medie.
        class Probe { public int n; public int[] dx, dy; public float[] w, c; public double all; public double[] size = new double[3]; }

        static Probe MakeProbe(Pic mini, int r, int most)
        {
            Pic t = Shrink(mini, 0, 0, mini.w, mini.h, 2 * r + 1, 2 * r + 1);
            int good = 0;
            for (int i = 0; i < t.k.Length; i++) if (t.k[i] > 0.5f) good++;
            int step = 1;
            while (good / (step * step) > most) step++;
            List<int> take = new List<int>();
            for (int y = 0; y <= 2 * r; y += step) for (int x = (y / step % 2) * (step / 2); x <= 2 * r; x += step) if (t.k[y * t.w + x] > 0.5f) take.Add(y * t.w + x);
            Probe p = new Probe(); p.n = take.Count;
            p.dx = new int[p.n]; p.dy = new int[p.n]; p.w = new float[p.n]; p.c = new float[p.n * 3];
            double[] mean = new double[3];
            for (int i = 0; i < p.n; i++)
            {
                int q = take[i];
                p.dx[i] = q % t.w - r; p.dy[i] = q / t.w - r; p.w[i] = t.k[q]; p.all += p.w[i];
                for (int z = 0; z < 3; z++) mean[z] += p.w[i] * t.c[q * 3 + z];
            }
            for (int i = 0; i < p.n; i++)
                for (int z = 0; z < 3; z++)
                {
                    double v = t.c[take[i] * 3 + z] - mean[z] / p.all;
                    p.size[z] += p.w[i] * v * v; p.c[i * 3 + z] = (float)(p.w[i] * v);
                }
            return p;
        }

        static double Match(Pic s, Probe p, int cx, int cy)
        {
            double a0 = 0, a1 = 0, a2 = 0, s0 = 0, s1 = 0, s2 = 0, q = 0;
            int at = cy * s.w + cx;
            for (int i = 0; i < p.n; i++)
            {
                int n = (at + p.dy[i] * s.w + p.dx[i]) * 3;
                float v0 = s.c[n], v1 = s.c[n + 1], v2 = s.c[n + 2], w = p.w[i];
                a0 += p.c[i * 3] * v0 + p.c[i * 3 + 1] * v1 + p.c[i * 3 + 2] * v2;
                s0 += w * v0; s1 += w * v1; s2 += w * v2;
                q += w * (v0 * v0 + v1 * v1 + v2 * v2);
            }
            a1 = p.size[0] + p.size[1] + p.size[2];
            a2 = q - (s0 * s0 + s1 * s1 + s2 * s2) / p.all;
            return a1 < 20 * p.all || a2 < 20 * p.all ? 0 : a0 / Math.Sqrt(a1 * a2);
        }

        struct Top { public double v; public int x, y; }

        // Cele mai bune locuri din zona, la distanta unul de altul.
        static List<Top> Best(Pic s, Probe p, int x0, int y0, int x1, int y1, int step, int apart, int count)
        {
            List<Top> all = new List<Top>();
            for (int y = y0; y <= y1; y += step) for (int x = x0; x <= x1; x += step) { Top t; t.x = x; t.y = y; t.v = Match(s, p, x, y); if (t.v > 0.2) all.Add(t); }
            all.Sort(delegate(Top a, Top b) { return b.v.CompareTo(a.v); });
            List<Top> o = new List<Top>();
            foreach (Top t in all)
            {
                bool far = true;
                foreach (Top u in o) if (Math.Abs(u.x - t.x) <= apart && Math.Abs(u.y - t.y) <= apart) { far = false; break; }
                if (far) { o.Add(t); if (o.Count >= count) break; }
            }
            return o;
        }

        // part: raza minimapului fata de inaltimea planului. near: unde eram, sau null.
        Spot Search(Pic mini, double part, Spot near)
        {
            int last = (int)Math.Min(90, Math.Max(24, mini.w / 2));
            double r = near != null ? last : Math.Max(20, Math.Min(last, 110 * part));
            List<Top> tops = null;
            double was = 0;
            while (true)
            {
                int ri = (int)Math.Round(r), h = Math.Max(8, (int)Math.Round(ri / part)), wide;
                // Peste 2000 de pixeli ar tine mult si nu mai spune nimic nou.
                if (h > 2000) { h = 2000; ri = Math.Max(8, (int)Math.Round(h * part)); }
                int pad = ri + 4;
                Pic s = Plan(h, pad, out wide);
                Probe p = MakeProbe(mini, ri, near != null || tops != null ? 2500 : 900);
                if (p.n < 60) return null;
                if (tops == null)
                {
                    if (near != null)
                    {
                        int nx = pad + (int)(near.X * wide), ny = pad + (int)(near.Y * h), d = Math.Max(6, (int)(ri * 0.12));
                        tops = Best(s, p, Math.Max(pad, nx - d), Math.Max(pad, ny - d), Math.Min(pad + wide - 1, nx + d), Math.Min(pad + h - 1, ny + d), 2, 0, 1);
                    }
                    else tops = Best(s, p, pad, pad, pad + wide - 1, pad + h - 1, 1, Math.Max(3, ri / 3), 6);
                    for (int i = 0; near != null && i < tops.Count; i++) tops[i] = Around(s, p, tops[i].x, tops[i].y, 1, pad, wide, h);
                }
                else
                {
                    double k = h / was;
                    for (int i = 0; i < tops.Count; i++)
                        tops[i] = Around(s, p, pad + (int)((tops[i].x + 0.5) * k), pad + (int)((tops[i].y + 0.5) * k), 1 + (int)Math.Ceiling(k), pad, wide, h);
                }
                if (tops.Count == 0) return null;
                tops.Sort(delegate(Top a, Top b) { return b.v.CompareTo(a.v); });
                if (r >= last)
                {
                    Top t = tops[0];
                    Spot o = new Spot(); o.Score = t.v;
                    o.X = (t.x - pad + 0.5 + Peak(s, p, t, 1, 0, pad, wide, h)) / wide; o.Y = (t.y - pad + 0.5 + Peak(s, p, t, 0, 1, pad, wide, h)) / h;
                    for (int i = 1; i < tops.Count; i++)
                        if (Math.Abs(tops[i].x - t.x) > ri / 8 || Math.Abs(tops[i].y - t.y) > ri / 8) { o.Second = tops[i].v; break; }
                    return o;
                }
                for (int i = 0; i < tops.Count; i++) { Top t = tops[i]; t.x -= pad; t.y -= pad; tops[i] = t; }
                was = h; r = Math.Min(last, r * 2);
            }
        }

        static Top Around(Pic s, Probe p, int cx, int cy, int d, int pad, int wide, int h)
        {
            Top o; o.v = -1; o.x = cx; o.y = cy;
            for (int y = Math.Max(pad, cy - d); y <= Math.Min(pad + h - 1, cy + d); y++)
                for (int x = Math.Max(pad, cx - d); x <= Math.Min(pad + wide - 1, cx + d); x++) { double v = Match(s, p, x, y); if (v > o.v) { o.v = v; o.x = x; o.y = y; } }
            return o;
        }

        // Varful dintre pixeli, pe o directie.
        static double Peak(Pic s, Probe p, Top t, int dx, int dy, int pad, int wide, int h)
        {
            if (t.x - dx < pad || t.y - dy < pad || t.x + dx > pad + wide - 1 || t.y + dy > pad + h - 1) return 0;
            double a = Match(s, p, t.x - dx, t.y - dy), b = Match(s, p, t.x + dx, t.y + dy), d = a - 2 * t.v + b;
            return d < -1e-9 ? Math.Max(-0.5, Math.Min(0.5, 0.5 * (a - b) / d)) : 0;
        }

        // Jocul poate arata alta raza decat spune (in cladiri alta decat afara): cand nu se potriveste, se incearca pe rand.
        static readonly double[] Ratios = { 1, 0.643, 1.556, 0.97, 1.03, 0.94, 1.06, 0.8, 1.25 };
        double ratio; int miss;
        double filled, black;                    // cat din minimap nu e negru; cat e negru de tot
        // Raportul confirmat de o potrivire sigura, afara (0) si in cladiri (1); acelasi peste tot.
        static readonly double[] sure = new double[2];
        public double Ratio { get { return ratio; } }

        DateTime sure1 = DateTime.MinValue, sure2 = DateTime.MinValue;   // ultima potrivire buna; ultima potrivire
        public Spot Find(Bitmap picture, double part, Spot near)
        {
            Spot o = Look(picture, part, near);
            if (o != null) { sure2 = DateTime.UtcNow; if (!o.Weak) sure1 = sure2; }
            return o;
        }
        Spot Look(Bitmap picture, double part, Spot near)
        {
            if (layers.Length == 0 || part <= 0.005 || part > 20) return null;
            Pic mini = Clean(FromBitmap(picture));
            System.Diagnostics.Stopwatch time = System.Diagnostics.Stopwatch.StartNew();
            if (ratio > 0)
            {
                Spot best = null; int which = at;
                // Langa locul de adineauri, intai pe acelasi desen: urcand o scara, se potriveste alt desen al etajului.
                for (int i = 0; near != null && i < layers.Length; i++)
                {
                    int k = (at + i) % layers.Length;
                    on = layers[k];
                    Spot o = Search(mini, part * ratio, near);
                    if (o != null && (best == null || o.Score > best.Score)) { best = o; which = k; }
                    if (best != null && best.Score > 0.85) break;
                }
                on = layers[which];
                if (Good(best, near, ratio)) { at = which; miss = 0; return best; }
                if (near != null)
                {
                    // O clipa mai slaba (monstri, vraji, apa): tinem urma cat locul e la un pas de cel dinainte. Cautarea
                    // pe tot etajul o face alt fir (MiniTrack), ca punctul sa nu stea pe loc pana se termina.
                    double most = part * (0.03 + 0.08 * Math.Min(1, (DateTime.UtcNow - sure2).TotalSeconds));
                    if (best == null || best.Score < 0.5 || (DateTime.UtcNow - sure1).TotalSeconds > 3) return null;
                    double wx = (best.X - near.X) * on.plan.w / on.plan.h, wy = best.Y - near.Y;
                    if (wx * wx + wy * wy > most * most) return null;
                    at = which; best.Weak = true; return best;
                }
                // Oriunde pe etaj, cat incape in jumatate de secunda; data viitoare de unde am ramas.
                for (int i = 0; i < layers.Length && (i == 0 || time.ElapsedMilliseconds < 500); i++)
                {
                    int k = (at + miss++) % layers.Length;
                    on = layers[k];
                    Spot o = Search(mini, part * ratio, null);
                    if (Good(o, null, ratio)) { at = k; miss = 0; return o; }
                }
                if (miss < 8 || miss < 2 * layers.Length) return null;
                ratio = 0; miss = 0;
            }
            // Marimea inca necunoscuta: intai cele doua obisnuite, apoi cate una din rest, unde cerem o potrivire sigura.
            if (miss % 8 == 0) { miss++; return Sweep(mini, part); }
            int n = miss - 1 - miss / 8; miss++;
            on = layers[n % layers.Length];
            double q = Ratios[2 + n / layers.Length % (Ratios.Length - 2)];
            Spot s = Search(mini, part * q, null);
            return s != null && s.Score > 0.85 && Good(s, null, q) ? Settle(mini, part, s, n % layers.Length, q) : null;
        }

        // Tot etajul dintr-o data, doar cu marimile obisnuite.
        public Spot Sweep(Bitmap picture, double part)
        {
            return layers.Length == 0 || part <= 0.005 || part > 20 ? null : Sweep(Clean(FromBitmap(picture)), part);
        }

        Spot Sweep(Pic mini, double part)
        {
            Spot best = null; int which = 0; double size = 0, other = 0;
            for (int i = 0; i < layers.Length * 2 && (best == null || best.Score < 0.85); i++)
            {
                on = layers[i % layers.Length];
                double q = Ratios[i / layers.Length];
                Spot s = Search(mini, part * q, null);
                if (s == null) continue;
                Spot less = best == null || s.Score > best.Score ? best : s, more = less == s ? best : s;
                // Alt loc la fel de bun, pe alt desen sau la alta marime, face potrivirea nesigura.
                if (less != null && Math.Abs(less.X - more.X) + Math.Abs(less.Y - more.Y) > 0.05) other = Math.Max(other, less.Score);
                if (more == s) { best = s; which = i % layers.Length; size = q; }
            }
            if (best == null) return null;
            best.Second = Math.Max(best.Second, Math.Min(other, best.Score));
            on = layers[which];
            return Good(best, null, size) ? Settle(mini, part, best, which, size) : null;
        }

        Spot Settle(Pic mini, double part, Spot s, int k, double q)
        {
            on = layers[k];
            double best = s.Score;
            ratio = q; at = k;
            for (int i = -3; i <= 3; i++)
            {
                double v = q * (1 + 0.01 * i);
                Spot t = i == 0 ? null : Search(mini, part * v, s);
                if (t != null && t.Score > best) { best = t.Score; ratio = v; t.Second = s.Second; s = t; }
            }
            miss = 0;
            return s;
        }

        bool Good(Spot s, Spot near, double q)
        {
            if (s == null || filled < 0.02) return false;
            if (near != null && Math.Abs(s.X - near.X) + Math.Abs(s.Y - near.Y) < 0.1 && s.Score > 0.72) return true;
            // Afara pamantul umple minimapul; negrul din jurul camerelor e doar in cladiri.
            if (on.kind == 0 && black > 0.3) return false;
            // Pe capturi reale: locul bun 0.72-0.98, un plan gresit cel mult 0.59 si fara diferenta fata de urmatorul loc.
            bool usual = sure[on.kind] > 0 && Math.Abs(q / sure[on.kind] - 1) < 0.07;
            // O camera mica intr-un minimap negru seamana cu multe altele.
            if (filled < 0.12) return usual ? s.Score > 0.9 && s.Score - s.Second > 0.12 : s.Score > 0.94 && s.Score - s.Second > 0.35;
            if (s.Score > 0.85 && s.Score - s.Second > 0.1) { sure[on.kind] = q; return true; }
            if (!usual && sure[on.kind] > 0) return false;
            return s.Score > 0.85 && s.Score - s.Second > 0.07 || s.Score > 0.72 && s.Score - s.Second > 0.2;
        }
    }

    // Incotro se uita jucatorul: jocul nu le spune addonurilor in dungeon, dar sageata din centrul minimapului o arata. O desenam noi
    // (varf alb, cerc inchis cu margine deschisa la coada), rotita din 8 in 8 grade, si o cautam in mijlocul imaginii.
    public class Heading
    {
        double size;                             // latura imaginii jocului cu sageata, in pixeli; 0 cat nu o stim
        int miss, seen;
        double last; DateTime when = DateTime.MinValue;
        readonly double[] sums = new double[20]; // cat de bine s-a potrivit fiecare marime pana acum
        // Cat de deschis e un punct al sagetii, in unitati de 1/32 din imagine, cu varful in sus; -1: nu e din sageata.
        const double Rim = 1.8;                  // marginea inchisa din jurul sagetii
        static double Ink(double x, double y)
        {
            double a = Math.Abs(x + 0.5), r = Math.Sqrt(a * a + (y - 4.8) * (y - 4.8));
            if (r < 2.7) return 0.06;
            if (r < 3.2) return 0.64;
            double half = (y + 8.1) * 0.52;      // jumatate din latimea varfului aici
            if (y > -8.1 && y < 3.9 && a < half) return a < 1.2 ? 0.68 : 0.43;
            if (r < 3.2 + Rim || y > -8.1 - 1.4 * Rim && y < 3.9 + Rim && a < half + Rim) return 0.03;
            return -1;
        }
        // Potrivirea sagetii la un unghi (grade spre stanga fata de nord) si o marime, cu centrul mutat putin.
        static double Fit(double[] g, int n, double size, double turn, double cx, double cy)
        {
            double k = 32 / size, c = Math.Cos(turn * Math.PI / 180), s = Math.Sin(turn * Math.PI / 180);
            int reach = (int)Math.Ceiling(size * 0.36);
            double sa = 0, sb = 0, saa = 0, sbb = 0, sab = 0; int m = 0;
            for (int y = -reach; y <= reach; y++)
                for (int x = -reach; x <= reach; x++)
                {
                    int ix = (int)cx + x, iy = (int)cy + y;
                    double ex = ix + 0.5 - cx, ey = iy + 0.5 - cy, want = Ink((ex * c - ey * s) * k, (ex * s + ey * c) * k);
                    if (want < 0) continue;              // in jur sunt pamantul si punctele altora: nu spun nimic
                    if (ix < 0 || iy < 0 || ix >= n || iy >= n) return -1;
                    double b = g[iy * n + ix];
                    sa += want; sb += b; saa += want * want; sbb += b * b; sab += want * b; m++;
                }
            double va = saa - sa * sa / m, vb = sbb - sb * sb / m;
            return m < 40 || va < 1e-6 || vb < 1e-4 * m ? -1 : (sab - sa * sb / m) / Math.Sqrt(va * vb);
        }

        public double Score, Other;
        // Grade spre stanga fata de nord, sau NaN daca sageata nu se vede clar.
        public double Read(Bitmap shot)
        {
            int n = Math.Min(120, Math.Min(shot.Width, shot.Height)), left = (shot.Width - n) / 2, top = (shot.Height - n) / 2;
            double[] g = new double[n * n];
            BitmapData d = shot.LockBits(new Rectangle(0, 0, shot.Width, shot.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
            try
            {
                byte[] row = new byte[n * 4];
                for (int y = 0; y < n; y++)
                {
                    System.Runtime.InteropServices.Marshal.Copy(new IntPtr(d.Scan0.ToInt64() + (long)(top + y) * d.Stride + left * 4), row, 0, row.Length);
                    for (int x = 0; x < n; x++) g[y * n + x] = Math.Min(row[x * 4], Math.Min(row[x * 4 + 1], row[x * 4 + 2])) / 255.0;   // cat alb e
                }
            }
            finally { shot.UnlockBits(d); }
            double mid = n / 2.0, best = -1, bt = 0, bs = 0, bx = mid, by = mid;
            List<double[]> all = new List<double[]>();
            double low = size > 0 ? size / 1.05 : 18, high = size > 0 ? size * 1.06 : Math.Min(96, n * 1.3), grow = size > 0 ? 1.05 : 1.1;
            int at0 = 0;
            for (double z = low; z <= high; z *= grow, at0++)
            {
                double top0 = -1;
                for (int t = 0; t < 360; t += 12)
                    for (int dy = -1; dy <= 1; dy++)
                        for (int dx = -1; dx <= 1; dx++)
                        {
                            double v = Fit(g, n, z, t, mid + dx * z / 24, mid + dy * z / 24);
                            all.Add(new double[] { v, t });
                            if (v > top0) top0 = v;
                            if (v > best) { best = v; bt = t; bs = z; bx = mid + dx * z / 24; by = mid + dy * z / 24; }
                        }
                if (size == 0) sums[at0] += top0;
            }
            // Marimea ramane aceeasi: dupa cateva imagini o stim pe cea care se potriveste mereu.
            if (size == 0 && ++seen >= 8)
            {
                int m0 = 0;
                for (int i = 1; i < at0; i++) if (sums[i] > sums[m0]) m0 = i;
                size = low * Math.Pow(1.1, m0); Array.Clear(sums, 0, sums.Length); seen = 0;
            }
            Other = -1;
            foreach (double[] a in all) if (Math.Abs((a[1] - bt + 540) % 360 - 180) > 50 && a[0] > Other) Other = a[0];
            for (double step = 6; step >= 1.5; step /= 2)
            {
                double at = bt;
                foreach (double t in new double[] { at - step, at + step }) { double v = Fit(g, n, bs, t, bx, by); if (v > best) { best = v; bt = t; } }
            }
            Score = best;
            // Un unghi aproape de cel de dinainte cere mai putina siguranta decat unul nou.
            bool near = (DateTime.UtcNow - when).TotalSeconds < 1.5 && Math.Abs((bt - last + 900) % 360 - 180) < 45;
            if (best < 0.6 || best - Other < (near ? 0.04 : 0.1)) { if (++miss > 40) { size = 0; miss = 0; } return double.NaN; }
            miss = 0; when = DateTime.UtcNow; last = (bt + 360) % 360;
            return last;
        }
        public double Size { get { return size; } set { size = value; } }
    }

    // Locul dupa minimap: cautat pe alt fir, de cateva ori pe secunda. Intre doua cautari punctul merge cu pozitia de la addon,
    // mutata cu cat a gresit ea ultima data. Daca minimapul nu se potriveste deloc pe etajul spus de addon, se cauta si pe celelalte
    // etaje ale dungeon-ului; cand unul se potriveste, il aratam pe acela.
    public class MiniTrack
    {
        public string Key = "";                  // etajul spus de addon
        public Func<string, KeyValuePair<Bitmap, int>> Load;   // imaginea de comparat a unui etaj si cate desene are pe rand
        MiniFind finder = new MiniFind(), scout = new MiniFind();
        string finderKey = "", scoutKey = "";    // ce etaj au
        readonly object gate = new object();
        volatile bool busy, scouting;            // cauta pe etajul pe care suntem; cauta pe altul
        volatile bool swap;                      // cautarea pe alt etaj a reusit: de acum acela e etajul pe care cautam
        bool fresh;                              // rezultat nou de la fir
        MiniFind.Spot found; string foundOn;
        int turn;                                // alt dungeon: ce cauta inca firul nu mai conteaza
        MiniFind.Spot last;
        string over = "";                        // etajul gasit de noi, cand nu e cel spus de addon
        int hits, next1;                         // de cate ori la rand s-a potrivit alt etaj; urmatorul etaj de incercat
        readonly Dictionary<string, double> floors = new Dictionary<string, double>();   // etajele dungeon-ului si inaltimea lor
        readonly Dictionary<string, int> ids = new Dictionary<string, int>(), pages = new Dictionary<string, int>();
        double ownHeight;
        int dungeon;
        double offX, offY, shotX, shotY;         // greseala addonului; unde credea ca suntem cand am copiat minimapul
        bool shotHad;
        DateTime good = DateTime.MinValue, next = DateTime.MinValue, since = DateTime.MinValue, back = DateTime.MinValue;
        DateTime lively = DateTime.MinValue;     // pana cand credem ca se misca

        readonly Heading heading = new Heading();
        double turned; long turnedAt;            // incotro se uita jucatorul si cand am vazut asta (sub gate)
        bool reload;                             // imaginea unui etaj s-a schimbat
        public void Changed() { reload = true; }
        // Fisierul planului unui etaj care nu a fost inca fotografiat cu pozitie exacta: poza pe camere, cu acelasi desen.
        public string RoomKey(string key) { int p; return pages.TryGetValue(key, out p) ? Link.KeyOf(true, dungeon, p) : null; }

        void Forget() { last = null; good = DateTime.MinValue; since = DateTime.UtcNow; offX = offY = 0; over = ""; lock (gate) { turn++; fresh = false; } }

        // Corecteaza l dupa minimap si, daca se poate acum, porneste urmatoarea cautare.
        public void Update(Link l, string key, bool visible, Func<Rectangle, Bitmap> grab)
        {
            if (key == "") { if (Key != "") { Key = ""; Forget(); } return; }
            if (l.Dungeon != 0)
            {
                if (l.Dungeon != dungeon) { dungeon = l.Dungeon; floors.Clear(); ids.Clear(); pages.Clear(); Forget(); }
                int id = Link.PlanId(dungeon, l.Floor);
                string k = Link.KeyOf(true, id, 31);
                floors[k] = l.FloorHeight; ids[k] = id; pages[k] = l.Floor; ownHeight = l.OwnHeight;
            }
            if (Key != key)
            {
                // Addonul spune alt etaj. Daca noi eram pe altul decat el, ramanem acolo pana se potriveste al lui.
                Key = key; back = DateTime.MinValue;
                if (over == key) { over = ""; offX = offY = 0; shotHad = false; }
                else if (over == "") Forget();
            }
            MiniFind.Spot got = null; string on = null;
            lock (gate) { if (fresh) { got = found; on = foundOn; fresh = false; } }
            double x = l.X, y = l.Y;
            bool had = l.HasPos;
            if (got != null)
            {
                string now = on == Key ? "" : on;
                bool first = last == null || now != over;
                if (now != over) { over = now; offX = offY = 0; }
                if (first || Math.Abs(got.X - last.X) + Math.Abs(got.Y - last.Y) > 0.0002) lively = DateTime.UtcNow.AddSeconds(1);
                last = got; good = DateTime.UtcNow;
                if (shotHad && over == "")
                {
                    double ex = got.X - shotX, ey = got.Y - shotY;
                    double k = first || Math.Abs(ex - offX) + Math.Abs(ey - offY) > 0.02 ? 1 : 0.5;
                    offX += (ex - offX) * k; offY += (ey - offY) * k;
                }
            }
            lock (gate) if (!l.HasFacing && DateTime.UtcNow.Ticks - turnedAt < 2 * TimeSpan.TicksPerSecond) { l.HasFacing = true; l.Facing = turned; }
            double age = (DateTime.UtcNow - good).TotalSeconds;
            if (over != "" && (age > 4 || !ids.ContainsKey(over))) Forget();
            if (over != "" && last != null)
            {
                l.Map = ids[over]; l.X = last.X; l.Y = last.Y; l.HasPos = true; l.Stale = age > 1.2;
                Array.Clear(l.Class, 0, l.Class.Length);   // locurile grupului sunt pe etajul addonului
            }
            else if (last != null && (age < 60 || !had))
            {
                // Fara pozitie de la addon, sau daca a sarit in alt loc de la ultima copie: locul de pe minimap, pana la urmatoarea cautare.
                bool jumped = !had || !shotHad || Math.Abs(x - shotX) + Math.Abs(y - shotY) > 0.06;
                // Fara addon (jocul 1.60.2) ramanem, sters, unde ne-am vazut ultima data.
                if (jumped && (age < 1.2 || !had)) { l.X = last.X; l.Y = last.Y; l.HasPos = true; l.Stale = age >= 1.2; }
                else if (!jumped && (age < 1.2 || l.Stale))
                {
                    l.X = Math.Max(0, Math.Min(1, x + offX)); l.Y = Math.Max(0, Math.Min(1, y + offY));
                    if (age < 1.2) l.Stale = false;
                }
            }
            if (swap && !busy)
            {
                MiniFind f = finder; finder = scout; scout = f;
                string k = finderKey; finderKey = scoutKey; scoutKey = k;
                swap = false;
            }
            if (!visible || l.MiniRect.Width < 50 || l.MiniRect.Width > 1200 || DateTime.UtcNow < next || busy) return;
            lock (gate) if (fresh) return;
            if (reload && !scouting) { reload = false; finderKey = scoutKey = ""; }
            Bitmap shot = grab(l.MiniRect);
            if (shot == null) return;
            shotX = x; shotY = y; shotHad = had;
            busy = true;
            // Cat nu ne gasim, tot mai rar: o cautare pe tot etajul costa mult mai mult.
            // Din mers sau la intoarcere, cat de des se poate; stand pe loc, mai rar.
            next = DateTime.UtcNow.AddMilliseconds(age < 1.2 ? (DateTime.UtcNow < lively ? 30 : 100) : Math.Min(3000, 400 + 60 * Math.Min(age, (DateTime.UtcNow - since).TotalSeconds)));
            MiniFind.Spot near = age < 3 ? last : null;
            string here = over != "" ? over : Key, other = "";
            double part = l.MiniPart, high, partHere = part, partOther = part;
            // Alt etaj: cand pe asta nu ne gasim de cateva secunde, sau, cand aratam altul decat addonul, din cand in cand al lui.
            if (over != "") { if (DateTime.UtcNow > back) { other = Key; back = DateTime.UtcNow.AddSeconds(hits > 0 ? 0 : 3); } }
            else if (age > 2.5 && (DateTime.UtcNow - since).TotalSeconds > 2.5 && floors.Count > 1 && ownHeight > 0)
            {
                List<string> rest = new List<string>();
                foreach (string k in floors.Keys) if (k != Key) rest.Add(k);
                int mine1; pages.TryGetValue(Key, out mine1);
                rest.Sort(delegate(string a, string b) { int d = Math.Abs(pages[a] - mine1) - Math.Abs(pages[b] - mine1); return d != 0 ? d : pages[a] - pages[b]; });
                if (rest.Count > 0) other = rest[next1 % rest.Count];
            }
            // Am pierdut urma: tot etajul il cauta celalalt fir, cat noi incercam mai departe langa ultimul loc.
            bool again = other == "" && near != null && age > 0.5;
            if (again) { other = here; hits = 0; }
            if (here != Key && floors.TryGetValue(here, out high) && high > 0 && ownHeight > 0) partHere = part * ownHeight / high;
            if (other != "" && other != Key && floors.TryGetValue(other, out high) && high > 0) partOther = part * ownHeight / high;
            int mine; lock (gate) mine = turn;
            if (other != "" && !scouting && !swap)
            {
                scouting = true;
                Bitmap copy = new Bitmap(shot);
                System.Threading.ThreadPool.QueueUserWorkItem(delegate
                {
                    System.Threading.Thread.CurrentThread.Priority = System.Threading.ThreadPriority.BelowNormal;   // jocul are intaietate
                    try
                    {
                        Ready(scout, ref scoutKey, other);
                        MiniFind.Spot o = scout.Sweep(copy, partOther);
                        if (o == null) { hits = 0; if (!again) next1++; }
                        else if (again || ++hits >= 2)
                        {
                            hits = 0;
                            lock (gate) if (mine == turn) { turn++; swap = true; found = o; foundOn = other; fresh = true; }
                        }
                    }
                    catch (Exception) { }
                    finally { copy.Dispose(); System.Threading.Thread.CurrentThread.Priority = System.Threading.ThreadPriority.Normal; scouting = false; }
                });
            }
            System.Threading.ThreadPool.QueueUserWorkItem(delegate
            {
                try
                {
                    double look = heading.Read(shot);
                    lock (gate) if (!double.IsNaN(look)) { if (Math.Abs((look - turned + 540) % 360 - 180) > 2) lively = DateTime.UtcNow.AddSeconds(1); turned = look; turnedAt = DateTime.UtcNow.Ticks; }
                    Ready(finder, ref finderKey, here);
                    MiniFind.Spot s = finder.Find(shot, partHere, near);
                    lock (gate) { if (mine == turn && s != null) { found = s; foundOn = here; fresh = true; } }
                }
                catch (Exception) { }
                finally { shot.Dispose(); busy = false; }
            });
        }

        void Ready(MiniFind f, ref string has, string key)
        {
            if (has == key) return;
            KeyValuePair<Bitmap, int> b = Load(key);
            if (b.Key == null) b = new KeyValuePair<Bitmap, int>(new Bitmap(8, 8), 1);
            using (b.Key) f.SetPlan(b.Key, b.Value);
            has = key;
        }
    }

    public enum Mode { Menu, Minimap, Map }

    public class MirrorForm : Form
    {
        IntPtr src = IntPtr.Zero;
        IntPtr thumb = IntPtr.Zero;
        readonly Timer timer = new Timer();
        SelectForm select;
        bool placed, help = true, haveRegion;
        int screenIndex = -1;
        // Zona, raportata la inaltimea jocului si ancorata in dreapta sus, ca interfata WoW.
        double fromRight, fromTop, side;
        string status = "";
        Mode mode = Mode.Menu;
        readonly MenuView menu = new MenuView();
        readonly Timer live = new Timer();
        Link link;                 // ultimul semnal bun de la addon
        DateTime linkTime = DateTime.MinValue;
        bool linked;
        int copiedSeq = -1, pendingSeq = -1;
        Bitmap pending; DateTime pendingTime; string pendingKey;
        string mapKey = "";
        int viewPage;              // etajul ales cu PageUp / PageDown; 0 = cel trimis de addon
        Bitmap mapImage, mapFit;   // harta salvata si varianta la marimea monitorului
        double zoom = 1, ax, ay, facing;
        bool arrow;
        bool faded;                // pozitia DungeonJournal e veche: punct semitransparent
        DateTime freshTime = DateTime.MinValue;
        readonly double[] mateX = new double[4], mateY = new double[4];
        readonly bool[] mate = new bool[4];
        // Culorile claselor din WoW, dupa ID.
        static readonly int[] ClassRgb = { 0xFFFFFF, 0xC69B6D, 0xF48CBA, 0xAAD372, 0xFFF468, 0xFFFFFF, 0xC41E3A, 0x0070DD,
            0x3FC7EB, 0x8788EE, 0x00FF98, 0xFF7C0A, 0xA330C9, 0x33937F, 0xFFFFFF, 0xFFFFFF };
        // Fereastra hartii: tot monitorul sau o zona din el (fractii din monitor).
        bool mapFull = true, sizing;
        double winX, winY, winW, winH;
        int preset = 2, spot = 4;      // 1-3 = PresetPart, 4 = facuta de mana; locul 0-8, -1 = mutata de mana
        bool wheelResize, onTop;
        int arrowSize = 100;                     // procente
        Rectangle smaller, bigger;               // butoanele ei din lista de taste de pe harta; goale cand lista e ascunsa

        int bossSize = 100;                      // la fel, pentru bossi
        bool bossNames = true;
        int textSize = 100;                      // si pentru numele lor
        Rectangle bossSmaller, bossBigger, textSmaller, textBigger;
        Dictionary<int, Bitmap> faces = new Dictionary<int, Bitmap>();   // fetele bossilor din dungeon-ul facesOf, rotunde
        int facesOf;

        void GrowBosses(int by)
        {
            bossSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, bossSize + by));
            DropFit(); SaveConfig(); Invalidate();
        }

        void GrowNames(int by)
        {
            textSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, textSize + by));
            DropFit(); SaveConfig(); Invalidate();
        }

        // Addonul fotografiaza o data fetele tuturor bossilor unui dungeon, cate 6 pe rand; aici le decupam.
        void LoadFaces(int dungeon)
        {
            if (facesOf == dungeon) return;
            facesOf = dungeon;
            foreach (Bitmap b in faces.Values) b.Dispose();
            faces.Clear();
            string f = Path.Combine(MapDir, Link.KeyOf(true, dungeon, 24) + ".png");
            if (!File.Exists(f)) return;
            try
            {
                using (Bitmap sheet = new Bitmap(f))
                    for (int n = 1; n <= 24; n++)
                    {
                        float w = sheet.Width / 6f, h = sheet.Height / 4f, d = sheet.Width * 150f / 1002;
                        float x = ((n - 1) % 6 + 0.5f) * w - d / 2, y = ((n - 1) / 6 + 0.5f) * h - d / 2;
                        int size = Math.Max(16, (int)d);
                        Bitmap face = new Bitmap(size, size, PixelFormat.Format32bppPArgb);
                        using (Graphics g = Graphics.FromImage(face))
                        using (Bitmap cut = new Bitmap(size, size, PixelFormat.Format32bppPArgb))
                        {
                            using (Graphics q = Graphics.FromImage(cut)) { q.InterpolationMode = InterpolationMode.HighQualityBicubic; q.DrawImage(sheet, new RectangleF(0, 0, size, size), new RectangleF(x, y, d, d), GraphicsUnit.Pixel); }
                            g.SmoothingMode = SmoothingMode.AntiAlias;
                            using (TextureBrush t = new TextureBrush(cut)) g.FillEllipse(t, 0.5f, 0.5f, size - 1, size - 1);
                        }
                        faces[n] = face;
                    }
            }
            catch (Exception) { }
        }

        // Bossii, numele lor si intrarile, peste plan; planul incepe la left, top si are w pe h pixeli.
        void DrawBosses(Graphics g, float left, float top, float w, float h)
        {
            Floor f = Floor.Of(mapKey);
            if (f == null) return;
            LoadFaces(f.Dungeon);
            float u = w / 1002, v = h / 668, much = bossSize / 100f;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBilinear;
            foreach (Floor.Boss b in f.Bosses)
            {
                // Doi bossi apropiati primesc cercuri mai mici, ca sa se vada amandoi.
                float size = 34 * much;
                foreach (Floor.Boss o in f.Bosses)
                    if (o != b) size = Math.Min(size, Math.Max(20 * Math.Min(1, much), (float)Math.Sqrt((o.X - b.X) * (o.X - b.X) + (o.Y - b.Y) * (o.Y - b.Y))));
                float r = size / 2 * u, x = left + b.X * u, y = top + b.Y * v, ring = Math.Max(1f, r * 0.06f);
                Bitmap face;
                using (Brush back = new SolidBrush(Theme.Orange)) g.FillEllipse(back, x - r, y - r, r * 2, r * 2);
                r -= ring;
                if (faces.TryGetValue(b.N, out face)) g.DrawImage(face, x - r, y - r, r * 2, r * 2);
                else
                {
                    using (Brush back = new SolidBrush(Theme.Card)) g.FillEllipse(back, x - r, y - r, r * 2, r * 2);
                    Theme.DrawText(g, b.Name.Substring(0, 1), Math.Max(8, r), FontStyle.Regular, Theme.Text, new RectangleF(x - r, y - r, r * 2, r * 2), StringAlignment.Center);
                }
            }
            // Un X pe cei omorati.
            int dead = link != null && linked ? link.Dead : 0;
            foreach (Floor.Boss b in f.Bosses)
            {
                if (b.N > 22 || (dead >> (22 - b.N) & 1) == 0) continue;
                float a = 10 * much * u, x = left + b.X * u, y = top + b.Y * v;
                foreach (bool under in new bool[] { true, false })
                    using (Pen p = new Pen(under ? Color.FromArgb(220, 0, 0, 0) : Color.FromArgb(0xF0, 0x3E, 0x36), (under ? 7.5f : 4.5f) * much * u))
                    {
                        p.StartCap = p.EndCap = LineCap.Round;
                        g.DrawLine(p, x - a, y - a, x + a, y + a); g.DrawLine(p, x - a, y + a, x + a, y - a);
                    }
            }
            if (bossNames)
                foreach (Floor.Boss b in f.Bosses)
                {
                    float px = Math.Max(6, 12 * u * textSize / 100f);
                    Outlined(g, b.Name, px, Theme.Text, left + b.TextX * u, top + b.Y * v + Math.Sign(b.TextY - b.Y) * (17 * much * u + px * 0.62f));
                }
            // Titlul sta jos; unde e un boss sub el, sta sus.
            bool low = true;
            foreach (Floor.Boss b in f.Bosses) if (b.Y > 622 && Math.Abs(b.X - 501) < 240) low = false;
            float line = Math.Max(11, 15 * u);
            Outlined(g, f.Title, line, Theme.Orange, left + w / 2, low ? top + h - line : top + line, true);
            foreach (PointF d in f.Doors) Entrance(g, left + d.X * u, top + d.Y * v, Math.Max(8, 20 * u * much));
        }

        // Intrarea: o usa verde cu o sageata spre ea, intr-un patrat cu latura size si mijlocul in x, y. La fel e si i_entrance.tga.
        static void Entrance(Graphics g, float x, float y, float size)
        {
            GraphicsState was = g.Save();
            g.TranslateTransform(x - size / 2, y - size / 2);
            g.ScaleTransform(size / 64, size / 64);
            Color green = Color.FromArgb(0x66, 0xF2, 0x7A);
            using (Brush back = new SolidBrush(Color.FromArgb(235, 0x12, 0x14, 0x17))) g.FillEllipse(back, 2, 2, 60, 60);
            using (Pen ring = new Pen(green, 3)) g.DrawEllipse(ring, 3.5f, 3.5f, 57, 57);
            using (GraphicsPath door = new GraphicsPath())
            using (Pen p = new Pen(green, 4.5f))
            {
                p.LineJoin = LineJoin.Round; p.StartCap = p.EndCap = LineCap.Round;
                door.AddLine(31, 47, 46, 47); door.AddLine(46, 47, 46, 17); door.AddLine(46, 17, 31, 17);
                g.DrawPath(p, door);
                g.DrawLine(p, 14, 32, 34, 32); g.DrawLine(p, 27, 24.5f, 34.5f, 32); g.DrawLine(p, 27, 39.5f, 34.5f, 32);
            }
            g.Restore(was);
        }

        // Text alb cu margine neagra, cu mijlocul in x, y. Winding: literele fontului au parti suprapuse, altfel raman dungi in ele.
        static void Outlined(Graphics g, string t, float px, Color c, float x, float y, bool plate = false)
        {
            using (Font f = Theme.Make(px, FontStyle.Regular))
            using (GraphicsPath path = new GraphicsPath(FillMode.Winding))
            using (StringFormat sf = new StringFormat())
            using (Pen edge = new Pen(Color.FromArgb(230, 0, 0, 0), Math.Max(1.5f, px / 9)))
            using (Brush ink = new SolidBrush(c))
            {
                sf.Alignment = sf.LineAlignment = StringAlignment.Center;
                edge.LineJoin = LineJoin.Round;
                path.AddString(t, f.FontFamily, (int)f.Style, px, new PointF(x, y), sf);
                // Un nume lung de la margine ramane intreg in fereastra.
                RectangleF b = path.GetBounds(), all = g.VisibleClipBounds;
                float over = x < all.Left || x > all.Right || b.Width + 8 > all.Width ? 0 : b.Right + 4 > all.Right ? all.Right - 4 - b.Right : b.Left - 4 < all.Left ? all.Left + 4 - b.Left : 0;
                if (over != 0) using (Matrix move = new Matrix(1, 0, 0, 1, over, 0)) path.Transform(move);
                // Titlul sta pe o placa inchisa, sa se citeasca si pe hartile portocalii.
                if (plate)
                    using (GraphicsPath back = Theme.Round(new RectangleF(b.X - px * 0.7f, y - px * 0.85f, b.Width + px * 1.4f, px * 1.7f), px * 0.5f))
                    using (Brush dark = new SolidBrush(Color.FromArgb(170, 12, 13, 17))) g.FillPath(dark, back);
                g.DrawPath(edge, path);
                g.FillPath(ink, path);
            }
        }

        void GrowArrow(int by)
        {
            arrowSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, arrowSize + by));
            SaveConfig(); Invalidate();
        }
        static readonly double[] PresetPart = { 1, 0.8, 0.6, 0.4 };
        Size lastClient = Size.Empty;
        readonly string cfg = Path.Combine(Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "MinimapMonitor2"), "config.txt");
        string MapDir { get { return Path.Combine(Path.GetDirectoryName(cfg), "maps"); } }
        bool Inside { get { return mode == Mode.Map && link != null && link.InInstance; } }
        // Pagina 31: poza hartii DungeonJournal, cu punctul lui live. Se poarta ca o harta de zona.
        bool Journal { get { return Inside && link.Page == 31; } }
        bool Dungeon { get { return Inside && link.Page != 31; } }
        // DungeonJournal isi arata harta live in joc: o oglindim pe toata fereastra.
        bool Live { get { return Inside && linked && (link.Big || mapImage == null) && link.LiveRect.Width >= 60 && link.LiveRect.Height >= 60; } }
        bool Mirror { get { return mode == Mode.Minimap; } }

        // Modul automat: ascuns langa ceas, apare in dungeon si se ascunde la iesire.
        readonly System.Threading.EventWaitHandle wake;
        readonly NotifyIcon tray = new NotifyIcon();
        readonly ToolStripMenuItem autoItem = new ToolStripMenuItem("Auto in dungeons");
        bool auto, inDungeon, quiet, begun;
        int autoCount;
        bool scanOpened, scanWasHidden;      // harta deschisa singura cat addonul salveaza dungeon-urile
        DateTime nextSearch = DateTime.MinValue;
        DateTime heard = DateTime.MinValue;
        IntPtr iconHandle = IntPtr.Zero;

        public MirrorForm(System.Threading.EventWaitHandle wakeUp)
        {
            wake = wakeUp;
            Text = "HdR Map";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            BackColor = Theme.Back;
            DoubleBuffered = true;
            KeyPreview = true;
            MinimumSize = new Size(240, 160);
            LoadConfig();
            BuildMenu();
            BuildTray();
            timer.Interval = 250;
            timer.Tick += delegate { Tick(); };
            live.Interval = 500;
            live.Tick += delegate { LiveTick(); };
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Begin();
        }

        // In dungeon fereastra apare fara sa ia mouse-ul sau tastele de la joc.
        protected override bool ShowWithoutActivation { get { return quiet; } }

        void Begin()
        {
            if (begun) return;
            begun = true;
            if (WindowState != FormWindowState.Normal) WindowState = FormWindowState.Normal;   // pornit din start /min
            tray.Visible = true;
            Tick();
            if (!placed) PlaceOn(PickScreen());
            timer.Start();
            live.Start();
        }

        void BuildTray()
        {
            using (Bitmap b = new Bitmap(32, 32))
            {
                using (Graphics g = Graphics.FromImage(b)) Theme.DrawLogo(g, new RectangleF(0, 0, 32, 32));
                IntPtr h = b.GetHicon();
                using (Icon t = Icon.FromHandle(h)) tray.Icon = (Icon)t.Clone();
                Icon = tray.Icon;
                // Clone pastreaza aceeasi imagine, deci handle-ul ramane pana la inchidere.
                iconHandle = h;
            }
            tray.Text = "HdR Map";
            ContextMenuStrip m = new ContextMenuStrip();
            m.Items.Add("Open", null, delegate { OpenByHand(); });
            autoItem.Click += delegate { SetAuto(!auto); };
            m.Items.Add(autoItem);
            m.Items.Add("Exit", null, delegate { Close(); });
            tray.ContextMenuStrip = m;
            tray.DoubleClick += delegate { OpenByHand(); };
            autoItem.Checked = auto;
            SyncMenu();
        }

        void TrayTip()
        {
            tray.ShowBalloonTip(4000, "HdR Map", "Waiting for a dungeon. Double-click this icon to open.", ToolTipIcon.None);
        }

        void OpenByHand()
        {
            Show();
            if (WindowState != FormWindowState.Normal) WindowState = FormWindowState.Normal;
            Activate();
        }

        void HideAway()
        {
            SetMode(Mode.Menu);
            Hide();
        }

        void SetAuto(bool on)
        {
            auto = on;
            autoItem.Checked = on;
            inDungeon = false; autoCount = 0;
            SaveConfig();
            if (!Visible) OpenByHand();
        }

        // Doua citiri la fel, ca o citire ratata sa nu inchida harta.
        void AutoStep(Link l)
        {
            if (!auto) return;
            if (l != null) heard = DateTime.UtcNow;
            else if (inDungeon && (DateTime.UtcNow - heard).TotalSeconds > 15)
            {
                // Addonul doarme afara: fara semnal mult timp inseamna ca am iesit.
                inDungeon = false;
                HideAway();
            }
            if (l == null || l.Scan >= 0) return;
            if (l.InInstance == inDungeon) { autoCount = 0; return; }
            if (++autoCount < 2) return;
            autoCount = 0;
            inDungeon = l.InInstance;
            if (!inDungeon) { HideAway(); return; }
            if (!AwayFromGame())
            {
                tray.ShowBalloonTip(5000, "HdR Map", "No second monitor found, so the map stays hidden. Double-click this icon to open it anyway.", ToolTipIcon.None);
                return;
            }
            ShowQuiet();
        }

        // Singura, harta nu are voie sa acopere jocul: alt monitor sau deloc.
        bool AwayFromGame()
        {
            if (!mapFull || src == IntPtr.Zero) return true;
            Screen[] all = Screen.AllScreens;
            string game = Screen.FromHandle(src).DeviceName;
            if (all[PickScreen()].DeviceName != game) return true;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName != game) { screenIndex = i; return true; }
            return false;
        }

        // Harta apare deasupra, fara sa ia mouse-ul sau tastele de la joc.
        void ShowQuiet()
        {
            quiet = true;
            try
            {
                SetMode(Mode.Map);
                Show();
                // Deasupra celorlalte ferestre de pe monitorul 2, dar fara sa devina activa.
                Native.SetWindowPos(Handle, new IntPtr(-1), 0, 0, 0, 0, 0x13);
                if (!onTop) Native.SetWindowPos(Handle, new IntPtr(-2), 0, 0, 0, 0, 0x13);
                UpdateThumb();
            }
            finally { quiet = false; }
        }

        void BuildMenu()
        {
            menu.Dock = DockStyle.Fill;
            menu.Clicked += delegate(object sender, ClickedArgs e) { OnMenu(e.Id); };
            menu.DragStart += delegate
            {
                Native.ReleaseCapture();
                Native.SendMessage(Handle, 0xA1, new IntPtr(2), IntPtr.Zero);   // muta fereastra ca de titlu
            };
            Controls.Add(menu);
        }

        void OnMenu(string id)
        {
            if (id == "minimap") SetMode(Mode.Minimap);
            else if (id == "map") SetMode(Mode.Map);
            else if (id == "auto") SetAuto(!auto);
            else if (id == "monitor") NextMonitor();
            else if (id == "settings") menu.Page = Page.Settings;
            else if (id == "close") menu.Page = Page.Confirm;
            else if (id == "yes") Close();
            else if (id == "hide") { HideAway(); TrayTip(); }
            else if (id == "no" || id == "home") menu.Page = Page.Home;
            else if (id == "ontop") { onTop = !onTop; SaveConfig(); }
            else if (id == "help") { help = !help; SaveConfig(); }
            else if (id == "arrow0" || id == "arrow1") GrowArrow(id == "arrow1" ? 10 : -10);
            else if (id == "wheel0" || id == "wheel1") { wheelResize = id == "wheel1"; SaveConfig(); }
            else if (id.StartsWith("size", StringComparison.Ordinal)) UsePreset(id[4] - '0');
            else if (id.StartsWith("spot", StringComparison.Ordinal)) UseSpot(id[4] - '0');
        }

        // Meniul arata mereu setarile de acum.
        void SyncMenu()
        {
            menu.Auto = auto; menu.WheelResize = wheelResize; menu.OnTop = onTop; menu.Help = help; menu.ArrowSize = arrowSize;
            menu.SizeAt = mapFull ? 0 : preset;
            menu.SpotAt = spot;
            menu.Percent = (int)Math.Round(winH * 100);
            string name = Screen.AllScreens[PickScreen()].DeviceName, digits = "";
            for (int i = name.Length - 1; i >= 0 && char.IsDigit(name[i]); i--) digits = name[i] + digits;
            menu.MonitorName = "Monitor " + (digits.Length > 0 ? digits : (PickScreen() + 1).ToString(CultureInfo.InvariantCulture));
            menu.Invalidate();
        }

        void NextMonitor()
        {
            screenIndex = (PickScreen() + 1) % Screen.AllScreens.Length;
            SaveConfig();
            PlaceOn(screenIndex);
        }

        void SetMode(Mode m)
        {
            EndSelect();
            mode = m;
            // Doar harta are nevoie de pozitie fluida; in rest ajunge o privire de doua ori pe secunda.
            live.Interval = m == Mode.Map ? 30 : 500;
            menu.Page = Page.Home;
            menu.Visible = m == Mode.Menu;
            TopMost = onTop && m == Mode.Map;
            if (m != Mode.Menu && !quiet) Focus();
            if (placed) PlaceOn(PickScreen());
            Tick();
            UpdateThumb();
            Invalidate();
        }

        void Tick()
        {
            if (wake.WaitOne(0)) OpenByHand();
            if (src != IntPtr.Zero && !Native.IsWindow(src))
            {
                Detach();
                if (auto && inDungeon) { inDungeon = false; HideAway(); }
            }
            if (src == IntPtr.Zero)
            {
                // Cautarea trece prin toate ferestrele din Windows: o data la doua secunde ajunge.
                if (DateTime.UtcNow < nextSearch) return;
                nextSearch = DateTime.UtcNow.AddSeconds(2);
                IntPtr found = FindGame(Handle);
                if (found == IntPtr.Zero) { SetStatus("Waiting for WoW to start..."); return; }
                int hr = Native.DwmRegisterThumbnail(Handle, found, out thumb);
                if (hr != 0) { thumb = IntPtr.Zero; SetStatus("Windows refused to mirror the game (0x" + hr.ToString("X8") + ")"); return; }
                src = found;
                lastClient = Size.Empty;
                PlaceOn(PickScreen());
            }
            if (Native.IsIconic(src)) { SetStatus("WoW is minimized."); return; }
            SetStatus("");
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            if (mode == Mode.Minimap && !haveRegion && select == null) StartSelect();
            if (c != lastClient) { lastClient = c; UpdateThumb(); }
        }

        // Copiaza de pe ecran o zona din fereastra jocului.
        Bitmap Grab(Rectangle m)
        {
            if (m.Width < 1 || m.Height < 1) return null;
            POINT o; o.X = 0; o.Y = 0;
            if (!Native.ClientToScreen(src, ref o)) return null;
            Bitmap b = new Bitmap(m.Width, m.Height, PixelFormat.Format32bppRgb);
            // Copiere simpla (SRCCOPY). Fara CAPTUREBLT, care face cursorul sa clipeasca.
            bool ok = false;
            IntPtr screen = Native.GetDC(IntPtr.Zero);
            using (Graphics g = Graphics.FromImage(b))
            {
                IntPtr dc = g.GetHdc();
                try { ok = Native.BitBlt(dc, 0, 0, m.Width, m.Height, screen, o.X + m.X, o.Y + m.Y, 0x00CC0020); }
                finally { g.ReleaseHdc(dc); }
            }
            Native.ReleaseDC(IntPtr.Zero, screen);
            if (ok) return b;
            b.Dispose();
            return null;
        }

        void LiveTick()
        {
            if (src == IntPtr.Zero || Native.IsIconic(src)) return;
            if (mode != Mode.Map)
            {
                Link peek = PeekLink();
                if (peek != null && peek.Scan < 0) scanOpened = false;
                if (peek != null && peek.Scan >= 0 && !scanOpened && select == null && AwayFromGame())
                {
                    // /hdrmap scan: hartile se salveaza doar cu harta deschisa, deci o deschidem noi.
                    scanOpened = true; scanWasHidden = !Visible;
                    linkTime = DateTime.UtcNow;
                    ShowQuiet();
                    return;
                }
                AutoStep(peek);
                return;
            }
            Link seen = ReadLink();
            AutoStep(seen);
            if (mode != Mode.Map) return;
            bool now = (DateTime.UtcNow - linkTime).TotalSeconds < 3;
            if (scanOpened && (!now || (seen != null && seen.Scan < 0)))
            {
                scanOpened = false;
                if (scanWasHidden) HideAway(); else SetMode(Mode.Menu);
                return;
            }
            if (now != linked) { linked = now; UpdateThumb(); Invalidate(); }
            if (link != null && link.HasPos && !Dungeon) MoveArrow();
            if (link != null) MoveMates();
            if (link != null && linked && link.HasPos && !link.Stale) freshTime = DateTime.UtcNow;
            bool old = Journal && (DateTime.UtcNow - freshTime).TotalMilliseconds > 400;
            if (old != faded) { faded = old; Invalidate(); }
        }

        Link PeekLink()
        {
            using (Bitmap b = Grab(new Rectangle(0, 0, Link.Block * Link.Blocks, 1)))
                return b == null ? null : Link.Read(b);
        }

        Link ReadLink()
        {
            Link l = PeekLink();
            if (l == null) return null;
            bool wasDungeon = Dungeon, wasLive = Live;
            Link old = link;
            UseMini(l);
            if (l.Capture && old != null) l.Dead = old.Dead;
            if (old != null && old.Dead != l.Dead) { DropFit(); Invalidate(); }
            link = l; linkTime = DateTime.UtcNow;
            if (old == null || old.InInstance != l.InInstance || old.Map != l.Map || old.Page != l.Page) viewPage = 0;
            string key = Link.KeyOf(l.InInstance, l.Map, viewPage > 0 ? viewPage : l.Page);
            if (l.Map != 0 && key != mapKey) { mapKey = key; arrow = false; Array.Clear(mate, 0, 4); LoadMapImage(); }
            if (old == null || old.Scan != l.Scan || (l.InInstance && (old.HasPos != l.HasPos || old.HasFacing != l.HasFacing || old.X != l.X || old.Y != l.Y))) Invalidate();
            if (old == null || old.LiveRect != l.LiveRect) { DropFit(); UpdateThumb(); Invalidate(); }
            if (Dungeon != wasDungeon || Live != wasLive) { DropFit(); UpdateThumb(); Invalidate(); }
            CopyMap(l);
            return l;
        }

        readonly MiniTrack mini = new MiniTrack();
        void UseMini(Link l)
        {
            if (mini.Load == null) mini.Load = MiniPicture;
            string key = l.InInstance && l.Page == 31 && l.Mini && viewPage == 0 ? Link.KeyOf(true, l.Map, l.Page) : "";
            mini.Update(l, key, !l.Capture && new Rectangle(Point.Empty, GameSize()).Contains(l.MiniRect), Grab);
        }

        // Cu ce se compara minimapul pe un etaj: desenul facut pentru asta (dungeonurile vechi) sau chiar planul.
        KeyValuePair<Bitmap, int> MiniPicture(string key)
        {
            string head = key.Substring(0, key.LastIndexOf('-'));
            for (int side = 1; side <= 3; side++)
            {
                string f = Path.Combine(MapDir, head + "-" + (20 + side) + ".png");
                if (File.Exists(f)) return new KeyValuePair<Bitmap, int>(new Bitmap(f), side);
            }
            string plan = PlanFile(key);
            return new KeyValuePair<Bitmap, int>(plan == null ? null : new Bitmap(plan), 1);
        }

        string PlanFile(string key)
        {
            string f = Path.Combine(MapDir, key + ".png"), room = mini.RoomKey(key);
            if (File.Exists(f)) return f;
            if (room != null) { f = Path.Combine(MapDir, room + ".png"); if (File.Exists(f)) return f; }
            return null;
        }

        // Harta deschisa in joc e copiata o data, apoi salvata doar daca era inca deschisa dupa copiere.
        void CopyMap(Link l)
        {
            if (!l.Capture) { DropPending(); copiedSeq = -1; return; }
            if (pending != null && pendingSeq == l.Seq)
            {
                if ((DateTime.UtcNow - pendingTime).TotalMilliseconds < 150) return;
                Bitmap done = pending; pending = null;
                copiedSeq = l.Seq;
                try
                {
                    Directory.CreateDirectory(MapDir);
                    done.Save(Path.Combine(MapDir, pendingKey + ".png"), ImageFormat.Png);
                }
                catch (Exception) { }
                mini.Changed();
                if (pendingKey.EndsWith("-24", StringComparison.Ordinal)) { facesOf = 0; DropFit(); Invalidate(); }
                if (pendingKey == mapKey) SetMapImage(done); else done.Dispose();
                return;
            }
            if (l.Seq == copiedSeq) return;
            Rectangle m = l.Rect;
            m.Intersect(new Rectangle(Point.Empty, GameSize()));
            if (m.Width < 100 || m.Height < 100) return;
            DropPending();
            pending = Grab(m);
            pendingSeq = l.Seq; pendingTime = DateTime.UtcNow;
            pendingKey = l.ShownKey;
        }

        void FlipPage(int by)
        {
            if (!Dungeon) return;
            int page = (viewPage > 0 ? viewPage : link.Page) + by;
            if (page < 1 || !File.Exists(Path.Combine(MapDir, Link.KeyOf(true, link.Map, page) + ".png"))) return;
            viewPage = page;
            mapKey = Link.KeyOf(true, link.Map, page);
            LoadMapImage();
        }

        void DropPending() { if (pending != null) { pending.Dispose(); pending = null; } }
        void DropFit() { if (mapFit != null) { mapFit.Dispose(); mapFit = null; } }

        void SetMapImage(Bitmap b)
        {
            if (mapImage != null) mapImage.Dispose();
            mapImage = b;
            DropFit();
            UpdateThumb();
            Invalidate();
        }

        void LoadMapImage()
        {
            Bitmap b = null;
            try
            {
                string f = PlanFile(mapKey);
                if (f != null) using (Bitmap t = new Bitmap(f)) b = new Bitmap(t);
            }
            catch (Exception) { b = null; }
            SetMapImage(b);
        }

        // Sageata aluneca spre pozitia noua, ca sa nu sara.
        DateTime moved = DateTime.MinValue, movedNow = DateTime.MinValue;
        void MoveArrow()
        {
            moved = movedNow; movedNow = DateTime.UtcNow;
            double dx = link.X - ax, dy = link.Y - ay;
            double turn = ((link.Facing - facing) % 360 + 540) % 360 - 180;
            if (!arrow || Math.Abs(dx) + Math.Abs(dy) > 0.05) { ax = link.X; ay = link.Y; facing = link.Facing; arrow = true; Invalidate(); return; }
            if (Math.Abs(dx) + Math.Abs(dy) < 0.00005 && Math.Abs(turn) < 0.5) return;
            // DungeonJournal isi netezeste singur punctul; in rest o netezire scurta.
            // Dupa minimap vine un loc nou de cateva ori pe secunda: alunecam spre el, sa nu sara.
            double dt = Math.Min(0.2, (DateTime.UtcNow - moved).TotalSeconds), slide = 1 - Math.Exp(-dt / 0.09);
            double k = !Journal ? 0.5 : link.Mini ? slide : 1;
            ax += dx * k; ay += dy * k; facing += turn * (Journal && link.Mini ? slide : 0.5);
            Invalidate();
        }

        // Grupul: la fel ca sageata, aluneca spre pozitia noua.
        void MoveMates()
        {
            bool changed = false;
            for (int i = 0; i < 4; i++)
            {
                bool on = link.Class[i] != 0;
                if (on)
                {
                    double dx = link.PX[i] - mateX[i], dy = link.PY[i] - mateY[i], far = Math.Abs(dx) + Math.Abs(dy);
                    if (!mate[i] || far > 0.05) { mateX[i] = link.PX[i]; mateY[i] = link.PY[i]; if (far > 0) changed = true; }
                    else if (far > 0.00005) { mateX[i] += dx * 0.3; mateY[i] += dy * 0.3; changed = true; }
                }
                if (on != mate[i]) { mate[i] = on; changed = true; }
            }
            if (changed) Invalidate();
        }

        void DrawMates(Graphics g, double left, double top, double w, double h, float spread, float r)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            for (int i = 0; i < 4; i++)
            {
                if (!mate[i]) continue;
                double turn = Math.PI * (i + 0.5) / 2;
                float x = (float)(left + mateX[i] * w + spread * Math.Cos(turn)), y = (float)(top + mateY[i] * h - spread * Math.Sin(turn));
                Color c = Color.FromArgb(255, Color.FromArgb(ClassRgb[link.Class[i] & 15]));
                using (Brush b = new SolidBrush(c)) g.FillEllipse(b, x - r, y - r, r * 2, r * 2);
                using (Pen p = new Pen(Color.Black, 2)) g.DrawEllipse(p, x - r, y - r, r * 2, r * 2);
            }
        }

        static Rectangle FitIn(Rectangle area, Size s)
        {
            double k = Math.Min((double)area.Width / s.Width, (double)area.Height / s.Height);
            int w = Math.Max(1, (int)Math.Round(s.Width * k)), h = Math.Max(1, (int)Math.Round(s.Height * k));
            return new Rectangle(area.X + (area.Width - w) / 2, area.Y + (area.Height - h) / 2, w, h);
        }

        void DrawMap(Graphics g)
        {
            if (Live) return;   // oglinda acopera harta noastra
            Rectangle area = ClientRectangle;
            bool scanning = linked && link != null && link.Scan >= 0;
            if (mapImage == null || scanning)
            {
                string m = scanning ? "Saving dungeon maps: " + link.Scan + "%\nDo not cover the game window."
                    : !linked ? "The addon sleeps outside dungeons.\n/hdrmap world turns on live zone maps."
                    : Journal ? "Open the map (M) once here.\nIt will stay on this monitor, with you on it."
                    : (Dungeon ? "This dungeon map is not saved yet.\nOpen the map (M) here,\nor type /hdrmap scan once in a city."
                               : "Open the map (M) once in this zone.\nIt will stay here, with you on it.");
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                Theme.DrawText(g, m, Math.Max(13f, Math.Min(34f, area.Width / 24f)), FontStyle.Bold, Theme.Orange, area, StringAlignment.Center);
                return;
            }
            Rectangle fit = FitIn(area, mapImage.Size);
            double z = Dungeon ? 1 : zoom, w = fit.Width * z, h = fit.Height * z;
            double left = Origin(area.X, area.Width, w, ax), top = Origin(area.Y, area.Height, h, ay);
            if (z == 1 && !sizing)
            {
                if (mapFit == null || mapFit.Size != fit.Size)
                {
                    DropFit();
                    mapFit = new Bitmap(fit.Width, fit.Height, PixelFormat.Format32bppPArgb);
                    using (Graphics q = Graphics.FromImage(mapFit))
                    {
                        q.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        q.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        q.DrawImage(mapImage, new Rectangle(Point.Empty, fit.Size));
                        DrawBosses(q, 0, 0, fit.Width, fit.Height);
                    }
                }
                g.DrawImage(mapFit, fit);
            }
            else
            {
                double k = mapImage.Width / w;
                RectangleF to = RectangleF.Intersect(new RectangleF((float)left, (float)top, (float)w, (float)h), area);
                RectangleF from = new RectangleF((float)((to.X - left) * k), (float)((to.Y - top) * k), (float)(to.Width * k), (float)(to.Height * k));
                g.InterpolationMode = InterpolationMode.Bilinear;
                g.DrawImage(mapImage, to, from, GraphicsUnit.Pixel);
                DrawBosses(g, (float)left, (float)top, (float)w, (float)h);
            }
            if (Dungeon)
            {
                // In dungeon jocul da doar numele camerei: cerc in mijlocul ei, nu pozitie exacta.
                if (viewPage > 0 && viewPage != link.Page) return;
                float dot = Math.Max(6f, (float)h / 90f);
                if (!link.HasPos) { DrawMates(g, left, top, w, h, Math.Max(16f, (float)h / 28f), dot); return; }
                float cx = (float)(left + link.X * w), cy = (float)(top + link.Y * h), rad = Math.Max(16f, (float)h / 28f);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                using (Brush glow = new SolidBrush(Color.FromArgb(90, Theme.Blue))) g.FillEllipse(glow, cx - rad, cy - rad, rad * 2, rad * 2);
                using (Pen ring = new Pen(Theme.Blue, 3)) g.DrawEllipse(ring, cx - rad, cy - rad, rad * 2, rad * 2);
                Theme.DrawText(g, "YOU", rad * 0.7f, FontStyle.Bold, Color.White, new RectangleF(cx - rad * 2, cy - rad, rad * 4, rad * 2), StringAlignment.Center);
                DrawMates(g, left, top, w, h, rad, dot);
                return;
            }
            DrawMates(g, left, top, w, h, 0, 9f * Math.Max(0.6f, ClientSize.Height / 1080f));
            if (!arrow) return;
            GraphicsState st = g.Save();
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TranslateTransform((float)(left + ax * w), (float)(top + ay * h));
            float u = Math.Max(0.6f, ClientSize.Height / 1080f);
            u *= arrowSize / 100f;
            g.ScaleTransform(u, u);
            if (!link.HasFacing)
            {
                // Directia nu se stie (DungeonJournal nu o da, sau sageata de pe minimap nu se vede clar): punct in loc de sageata.
                using (Brush b = new SolidBrush(Color.FromArgb(faded ? 90 : 255, Theme.Orange))) g.FillEllipse(b, -10, -10, 20, 20);
                using (Pen p = new Pen(Color.FromArgb(faded ? 110 : 255, Color.Black), 2)) g.DrawEllipse(p, -10, -10, 20, 20);
                g.Restore(st);
                return;
            }
            g.RotateTransform((float)-facing);
            PointF[] tri = new PointF[] { new PointF(0, -19), new PointF(13, 15), new PointF(0, 7), new PointF(-13, 15) };
            using (Brush b = new SolidBrush(Color.FromArgb(faded ? 90 : 255, Theme.Orange))) g.FillPolygon(b, tri);
            using (Pen p = new Pen(Color.FromArgb(faded ? 110 : 255, Color.Black), 2)) g.DrawPolygon(p, tri);
            g.Restore(st);
        }

        // Marginea hartii pe o axa: centrata daca incape, altfel urmareste personajul.
        static double Origin(int start, int view, double size, double at)
        {
            if (size <= view) return start + (view - size) / 2;
            return start + Math.Max(view - size, Math.Min(0, view / 2.0 - at * size));
        }

        void Detach()
        {
            EndSelect();
            if (thumb != IntPtr.Zero) Native.DwmUnregisterThumbnail(thumb);
            thumb = IntPtr.Zero; src = IntPtr.Zero;
        }

        void SetStatus(string s) { if (s != status) { status = s; menu.Note = s; Invalidate(); } }

        static IntPtr FindGame(IntPtr self)
        {
            IntPtr best = IntPtr.Zero; int bestScore = 1; 
            Native.EnumWindows(delegate(IntPtr h, IntPtr l)
            {
                if (h == self || !Native.IsWindowVisible(h)) return true;
                StringBuilder sb = new StringBuilder(256);
                Native.GetWindowText(h, sb, 256);
                if (sb.Length == 0) return true;
                uint pid; Native.GetWindowThreadProcessId(h, out pid);
                string name;
                try { using (Process p = Process.GetProcessById((int)pid)) name = p.ProcessName.ToLowerInvariant(); }
                catch (Exception) { return true; }
                if (name == "explorer" || name.StartsWith("wowup") || name.StartsWith("wowhead")) return true;
                int score = 0;
                if (sb.ToString() == "World of Warcraft") score += 2;
                if (name.StartsWith("wow")) score += 2;
                if (score > bestScore) { bestScore = score; best = h; }
                return true;
            }, IntPtr.Zero);
            return best;
        }

        int PickScreen()
        {
            Screen[] all = Screen.AllScreens;
            if (screenIndex >= 0 && screenIndex < all.Length) return screenIndex;
            string game = src != IntPtr.Zero ? Screen.FromHandle(src).DeviceName : Screen.PrimaryScreen.DeviceName;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName != game) return i;
            return 0;
        }

        void PlaceOn(int i)
        {
            placed = true;
            Rectangle full = Screen.AllScreens[i].Bounds;
            if (mode == Mode.Menu)
            {
                // Meniul mutat cu mouse-ul ramane unde l-ai pus.
                Rectangle m = MenuOn(full);
                if (Size != m.Size || !full.Contains(Bounds)) Bounds = m;
            }
            else Bounds = mode == Mode.Map && !mapFull ? WindowOn(full) : full;
            // Windows 11: colturi rotunjite doar la meniu. Pe Windows 10 cererea e ignorata.
            int corner = mode == Mode.Menu ? 2 : 1;
            Native.DwmSetWindowAttribute(Handle, 33, ref corner, 4);
            SyncMenu();
            if (select != null) select.Bounds = Bounds;
            UpdateThumb();
            Invalidate();
        }

        static Rectangle MenuOn(Rectangle full)
        {
            double k = Math.Max(0.7, Math.Min(full.Width / 760.0, full.Height / 800.0));
            int w = (int)Math.Round(MenuView.W * k), h = (int)Math.Round(MenuView.H * k);
            return new Rectangle(full.X + (full.Width - w) / 2, full.Y + (full.Height - h) / 2, w, h);
        }

        // Cea mai mare harta intreaga care incape pe monitor.
        Size Biggest(Rectangle full)
        {
            return FitIn(full, mapImage != null && !Dungeon ? mapImage.Size : new Size(1500, 1000)).Size;
        }

        // Marimea noua a ferestrei, in pixeli; ramane in coltul ales sau pe centrul ei.
        void SetWindow(double w, double h)
        {
            Rectangle f = Screen.AllScreens[PickScreen()].Bounds;
            double cx = winX + winW / 2, cy = winY + winH / 2;
            winW = Math.Min(1, w / f.Width); winH = Math.Min(1, h / f.Height);
            if (spot >= 0) { winX = (1 - winW) * (spot % 3) / 2; winY = (1 - winH) * (spot / 3) / 2; }
            else
            {
                winX = Math.Max(0, Math.Min(cx - winW / 2, 1 - winW));
                winY = Math.Max(0, Math.Min(cy - winH / 2, 1 - winH));
            }
            PlaceOn(PickScreen());
            SaveConfig();
        }

        // 0 = tot monitorul, 1-3 = mare, medie, mica.
        void UsePreset(int n)
        {
            mapFull = n == 0;
            if (mapFull) { PlaceOn(PickScreen()); SaveConfig(); return; }
            preset = n;
            Size big = Biggest(Screen.AllScreens[PickScreen()].Bounds);
            SetWindow(big.Width * PresetPart[n], big.Height * PresetPart[n]);
        }

        void UseSpot(int n)
        {
            spot = n;
            if (winW <= 0 || winH <= 0) { UsePreset(2); return; }
            mapFull = false;
            Rectangle f = Screen.AllScreens[PickScreen()].Bounds;
            SetWindow(winW * f.Width, winH * f.Height);
        }

        // Rotita: mareste sau micsoreaza toata fereastra hartii.
        void ResizeBy(bool bigger)
        {
            if (mode != Mode.Map || sizing) return;
            Rectangle f = Screen.AllScreens[PickScreen()].Bounds;
            double w = Width, h = Height;
            if (mapFull)
            {
                if (bigger) return;
                Size big = Biggest(f);
                w = big.Width; h = big.Height;
                mapFull = false;
            }
            double k = bigger ? 1.06 : 1 / 1.06;
            double most = Math.Min(f.Width / w, f.Height / h);
            if (bigger && most < 1.005) { UsePreset(0); return; }
            k = Math.Min(k, most);
            if (!bigger) k = Math.Min(1, Math.Max(k, Math.Max(MinimumSize.Width / w, MinimumSize.Height / h)));
            preset = 4;
            SetWindow(w * k, h * k);
        }

        Rectangle WindowOn(Rectangle full)
        {
            int w = Math.Max(MinimumSize.Width, Math.Min(full.Width, (int)Math.Round(winW * full.Width)));
            int h = Math.Max(MinimumSize.Height, Math.Min(full.Height, (int)Math.Round(winH * full.Height)));
            int x = full.X + (int)Math.Round(winX * full.Width), y = full.Y + (int)Math.Round(winY * full.Height);
            x = Math.Max(full.Left, Math.Min(x, full.Right - w));
            y = Math.Max(full.Top, Math.Min(y, full.Bottom - h));
            return new Rectangle(x, y, w, h);
        }

        // Dupa mutare sau redimensionare cu mouse-ul: tine minte monitorul si zona.
        void RememberWindow()
        {
            Screen on = Screen.FromRectangle(Bounds);
            Screen[] all = Screen.AllScreens;
            for (int i = 0; i < all.Length; i++) if (all[i].DeviceName == on.DeviceName) screenIndex = i;
            Rectangle f = on.Bounds;
            if (Bounds == f) mapFull = true;
            else
            {
                if (mapFull || Math.Abs(Width - winW * f.Width) > 2 || Math.Abs(Height - winH * f.Height) > 2) preset = 4;
                spot = -1;
                mapFull = false;
                winX = (double)(Left - f.Left) / f.Width; winY = (double)(Top - f.Top) / f.Height;
                winW = (double)Width / f.Width; winH = (double)Height / f.Height;
            }
            SaveConfig();
        }

        void ToggleFull()
        {
            if (mode != Mode.Map) return;
            if (!mapFull || winW <= 0 || winH <= 0) { UsePreset(mapFull ? 2 : 0); return; }
            mapFull = false;
            PlaceOn(PickScreen());
            SaveConfig();
        }

        // Fereastra nu are chenar, asa ca marginile si mutarea sunt tratate aici, doar pentru harta.
        protected override void WndProc(ref Message m)
        {
            if (mode == Mode.Map)
            {
                if (m.Msg == 0x84) // WM_NCHITTEST
                {
                    long v = m.LParam.ToInt64();
                    Point p = PointToClient(new Point((short)(v & 0xFFFF), (short)((v >> 16) & 0xFFFF)));
                    const int edge = 12;
                    if (smaller.Contains(p) || bigger.Contains(p) || bossSmaller.Contains(p) || bossBigger.Contains(p) || textSmaller.Contains(p) || textBigger.Contains(p)) { m.Result = new IntPtr(1); return; }   // butoanele de pe harta
                    bool l = p.X < edge, r = p.X >= ClientSize.Width - edge;
                    bool t = p.Y < edge, b = p.Y >= ClientSize.Height - edge;
                    int hit = mapFull ? 1 : 2;   // interior: fix pe tot monitorul, mutabil ca fereastra
                    if (t) hit = l ? 13 : (r ? 14 : 12);
                    else if (b) hit = l ? 16 : (r ? 17 : 15);
                    else if (l) hit = 10;
                    else if (r) hit = 11;
                    m.Result = new IntPtr(hit);
                    return;
                }
                if (m.Msg == 0xA3) { ToggleFull(); return; } // dublu click pe fereastra mutabila
                if (m.Msg == 0x231) sizing = true;
                if (m.Msg == 0x214) { KeepAspect(ref m); return; }
            }
            base.WndProc(ref m);
            if (m.Msg == 0x232 && mode == Mode.Menu)
            {
                // Meniul tras pe alt monitor: de acum totul apare acolo.
                string on = Screen.FromRectangle(Bounds).DeviceName;
                Screen[] all = Screen.AllScreens;
                for (int i = 0; i < all.Length; i++) if (all[i].DeviceName == on && i != PickScreen()) { screenIndex = i; SaveConfig(); }
            }
            if (m.Msg == 0x232 && sizing)
            {
                sizing = false;
                if (mode == Mode.Map) RememberWindow();
                UpdateThumb();
                Invalidate();
            }
        }

        // La redimensionare pastreaza proportiile hartii, ca sa nu apara benzi goale.
        void KeepAspect(ref Message m)
        {
            m.Result = new IntPtr(1);
            if (Dungeon || mapImage == null || zoom != 1) return;
            RECT q = (RECT)Marshal.PtrToStructure(m.LParam, typeof(RECT));
            double aspect = (double)mapImage.Width / mapImage.Height;
            int grip = m.WParam.ToInt32();   // 3 sus, 6 jos, 4-5 colturi sus; restul: laterale si colturi jos
            if (grip == 3 || grip == 6) q.Right = q.Left + (int)Math.Round((q.Bottom - q.Top) * aspect);
            else
            {
                int h = (int)Math.Round((q.Right - q.Left) / aspect);
                if (grip == 4 || grip == 5) q.Top = q.Bottom - h; else q.Bottom = q.Top + h;
            }
            Marshal.StructureToPtr(q, m.LParam, false);
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (mode != Mode.Map) return;
            UpdateThumb();
            Invalidate();
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            if (e.Button != MouseButtons.Left || mode != Mode.Map) return;
            if (smaller.Contains(e.Location)) GrowArrow(-10); else if (bigger.Contains(e.Location)) GrowArrow(10);
            else if (bossSmaller.Contains(e.Location)) GrowBosses(-10); else if (bossBigger.Contains(e.Location)) GrowBosses(10);
            else if (textSmaller.Contains(e.Location)) GrowNames(-10); else if (textBigger.Contains(e.Location)) GrowNames(10);
        }

        protected override void OnMouseDoubleClick(MouseEventArgs e)
        {
            base.OnMouseDoubleClick(e);
            if (smaller.Contains(e.Location) || bigger.Contains(e.Location) || bossSmaller.Contains(e.Location) || bossBigger.Contains(e.Location) || textSmaller.Contains(e.Location) || textBigger.Contains(e.Location)) return;
            if (e.Button == MouseButtons.Left) ToggleFull();
        }

        Size GameSize()
        {
            RECT r;
            if (src == IntPtr.Zero || !Native.GetClientRect(src, out r)) return Size.Empty;
            return new Size(r.Right - r.Left, r.Bottom - r.Top);
        }

        static RECT ToRect(Rectangle r)
        {
            RECT x; x.Left = r.Left; x.Top = r.Top; x.Right = r.Right; x.Bottom = r.Bottom; return x;
        }

        Rectangle Fit(Size s) { return FitIn(ClientRectangle, s); }

        void UpdateThumb()
        {
            if (thumb == IntPtr.Zero) return;
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            Rectangle from = new Rectangle(Point.Empty, c);
            bool liveMap = select == null && Live;
            if (liveMap)
            {
                from.Intersect(link.LiveRect);
                if (from.Width < 16 || from.Height < 16) return;
            }
            else if (select == null && Mirror && haveRegion)
            {
                int s = Math.Max(16, Math.Min((int)Math.Round(side * c.Height), Math.Min(c.Width, c.Height)));
                int x = c.Width - (int)Math.Round(fromRight * c.Height);
                int y = (int)Math.Round(fromTop * c.Height);
                x = Math.Max(0, Math.Min(x, c.Width - s));
                y = Math.Max(0, Math.Min(y, c.Height - s));
                from = new Rectangle(x, y, s, s);
            }
            ThumbProps p = new ThumbProps();
            p.Flags = 0x1F; // destinatie, sursa, opacitate, vizibil, doar zona client
            p.Dest = ToRect(FitIn(ClientRectangle, from.Size));
            p.Source = ToRect(from);
            p.Opacity = 255; p.ClientOnly = true;
            p.Visible = select != null || liveMap || (Mirror && haveRegion);
            if (from.Width < 1 || from.Height < 1) return;
            Native.DwmUpdateThumbnailProperties(thumb, ref p);
        }

        void StartSelect()
        {
            if (mode != Mode.Minimap || select != null || thumb == IntPtr.Zero) return;
            select = new SelectForm();
            select.Bounds = Bounds;
            select.Done += delegate { FinishSelect(); };
            select.Cancelled += delegate { if (haveRegion) EndSelect(); else SetMode(Mode.Menu); };
            UpdateThumb();
            select.Show(this);
            select.Bounds = Bounds;
            select.Activate();
        }

        void FinishSelect()
        {
            Size c = GameSize();
            if (c.Width < 100 || c.Height < 100) return;
            Rectangle f = Fit(c);
            double k = (double)c.Width / f.Width, h = c.Height;
            double r = select.Radius * k;
            double cx = (select.Center.X - f.X) * k, cy = (select.Center.Y - f.Y) * k;
            fromRight = (c.Width - (cx - r)) / h;
            fromTop = (cy - r) / h;
            side = 2 * r / h;
            haveRegion = true;
            SaveConfig();
            EndSelect();
        }

        void EndSelect()
        {
            if (select == null) return;
            SelectForm s = select; select = null;
            s.Hide();
            BeginInvoke(new MethodInvoker(s.Dispose));
            UpdateThumb();
            Invalidate();
        }

        // Muta sau redimensioneaza zona cu pixeli din joc.
        void Nudge(int dx, int dy, int grow)
        {
            Size c = GameSize();
            if (!Mirror || !haveRegion || select != null || c.Height < 100) return;
            double h = c.Height;
            double max = Math.Min(c.Width, c.Height) / h;
            double ns = Math.Max(32 / h, Math.Min(side + 2 * grow / h, max));
            double d = (ns - side) / 2;
            side = ns;
            fromRight = Math.Max(side, Math.Min(fromRight + d - dx / h, c.Width / h));
            fromTop = Math.Max(0, Math.Min(fromTop - d + dy / h, 1 - side));
            UpdateThumb();
            SaveConfig();
        }

        protected override void OnMouseWheel(MouseEventArgs e)
        {
            bool ctrl = (ModifierKeys & Keys.Control) != 0;
            if (mode == Mode.Map && ctrl != wheelResize) ResizeBy(e.Delta > 0); else ZoomBy(e.Delta > 0);
        }

        void ZoomBy(bool closer)
        {
            if (Live) return;
            if (Mirror) { Nudge(0, 0, closer ? -3 : 3); return; }
            if (mode != Mode.Map || Dungeon) return;
            zoom = Math.Max(1, Math.Min(8, closer ? zoom * 1.25 : zoom / 1.25));
            if (zoom < 1.01) zoom = 1;
            SaveConfig(); Invalidate();
        }

        protected override bool ProcessCmdKey(ref Message msg, Keys k)
        {
            if (k == Keys.Escape)
            {
                if (mode != Mode.Menu) SetMode(Mode.Menu);
                else menu.Page = menu.Page == Page.Home ? Page.Confirm : Page.Home;
                return true;
            }
            if (mode == Mode.Menu && menu.Page == Page.Confirm)
            {
                if (k == Keys.Y || k == Keys.Enter) Close();
                else if (k == Keys.N) menu.Page = Page.Home;
                return true;
            }
            if (k == Keys.D1 || k == Keys.NumPad1) { SetMode(Mode.Minimap); return true; }
            if (k == Keys.D2 || k == Keys.NumPad2) { SetMode(Mode.Map); return true; }
            if (k == Keys.M) { NextMonitor(); return true; }
            if (k == Keys.S && mode == Mode.Menu) { menu.Page = menu.Page == Page.Settings ? Page.Home : Page.Settings; return true; }
            if (k == Keys.A && mode == Mode.Menu) { SetAuto(!auto); return true; }
            if (mode == Mode.Menu) return base.ProcessCmdKey(ref msg, k);
            switch (k)
            {
                case Keys.S: if (mode == Mode.Minimap) StartSelect(); return true;
                case Keys.R: ToggleFull(); return true;
                case Keys.P: if (mode == Mode.Map) UsePreset(mapFull ? 1 : (preset >= 3 ? 0 : preset + 1)); return true;
                case Keys.PageUp: FlipPage(-1); return true;
                case Keys.PageDown: FlipPage(1); return true;
                case Keys.H: help = !help; SaveConfig(); Invalidate(); return true;
                case Keys.Left: if (mode == Mode.Map) GrowArrow(-10); else Nudge(-1, 0, 0); return true;
                case Keys.Right: if (mode == Mode.Map) GrowArrow(10); else Nudge(1, 0, 0); return true;
                case Keys.Up: if (mode == Mode.Map) GrowBosses(10); else Nudge(0, -1, 0); return true;
                case Keys.Down: if (mode == Mode.Map) GrowBosses(-10); else Nudge(0, 1, 0); return true;
                case Keys.Oemcomma: if (mode == Mode.Map) GrowNames(-10); return true;
                case Keys.OemPeriod: if (mode == Mode.Map) GrowNames(10); return true;
                case Keys.N: if (mode != Mode.Map) break; bossNames = !bossNames; DropFit(); SaveConfig(); Invalidate(); return true;
                case Keys.Add: case Keys.Oemplus: case Keys.Oemplus | Keys.Shift: ZoomBy(true); return true;
                case Keys.Subtract: case Keys.OemMinus: ZoomBy(false); return true;
            }
            return base.ProcessCmdKey(ref msg, k);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (mode == Mode.Map && src != IntPtr.Zero) DrawMap(e.Graphics);
            e.Graphics.ResetTransform();
            if (mode == Mode.Map && !mapFull)
            {
                using (Pen rim = new Pen(Theme.Orange, 2)) e.Graphics.DrawRectangle(rim, 1, 1, ClientSize.Width - 2, ClientSize.Height - 2);
            }
            string t = status;
            smaller = bigger = bossSmaller = bossBigger = textSmaller = textBigger = Rectangle.Empty;
            bool keys = help && ClientSize.Width >= 800 && ClientSize.Height >= 450 && mode != Mode.Menu;
            // Intr-o fereastra mica textul ar acoperi harta.
            if (keys) t += (t.Length > 0 ? "\n\n" : "") + (mode == Mode.Minimap
                ? "S  -  select minimap\nWheel, + / -  -  zoom\nArrows  -  move\n2  -  Map"
                : (linked ? (Live || Journal ? "Live dungeon map" : "Addon: connected") : "Addon: sleeping or not found") + (wheelResize ? "\nWheel  -  resize" + (Dungeon ? "" : "\nCtrl + wheel, + / -  -  zoom") : (Dungeon ? "" : "\nWheel, + / -  -  zoom") + "\nCtrl + wheel  -  resize")
                    + "\nP  -  next size\nDrag edges  -  resize\nR / double-click  -  " + (mapFull ? "window" : "full screen")
                    + (mapFull ? "" : "\nDrag inside  -  move") + (Dungeon ? "\nPageUp / PageDown  -  floor" : "") + "\n1  -  Minimap\nLeft / Right  -  arrow size\nUp / Down  -  boss size\n<  /  >  -  boss name size\nN  -  " + (bossNames ? "hide" : "show") + " boss names")
                + "\nM  -  other monitor\nH  -  hide this text\nEsc  -  menu";
            if (t.Length == 0 || mode == Mode.Menu) return;
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            using (Font f = Theme.Make(17, FontStyle.Regular))
            using (Brush back = new SolidBrush(Color.FromArgb(225, Theme.Card)))
            using (Brush bar = new SolidBrush(Theme.Orange))
            using (Brush ink = new SolidBrush(Theme.Text))
            {
                g.FillRectangle(back, 20, 20, 186, 46);
                Theme.DrawLogo(g, new RectangleF(28, 25, 36, 36));
                Theme.DrawText(g, "HdR Map", 18, FontStyle.Regular, Theme.Text, new RectangleF(68, 20, 138, 46), StringAlignment.Near);
                SizeF z = g.MeasureString(t, f);
                // Intr-o fereastra scunda raman doar tastele.
                bool size = keys && mode == Mode.Map && 66 + z.Height + 20 + 126 < ClientSize.Height;
                float wide = z.Width + 28, high = z.Height + 20 + (size ? 126 : 0);
                g.FillRectangle(back, 20, 66, wide, high);
                g.FillRectangle(bar, 20, 66, wide, 2);
                // Starea addonului, verde sau rosie, si tastele folosite des, portocalii.
                string[] rows = t.Split('\n');
                using (Brush good = new SolidBrush(Color.FromArgb(0x5F, 0xD3, 0x8A)))
                using (Brush wrong = new SolidBrush(Color.FromArgb(0xFF, 0x6B, 0x61)))
                    for (int i = 0; i < rows.Length; i++)
                    {
                        string w = rows[i];
                        Brush b = !keys ? ink : w == "Live dungeon map" || w == "Addon: connected" ? good : w.StartsWith("Addon: ") ? wrong
                            : w.StartsWith("Wheel") || w.StartsWith("Ctrl + wheel") || w.StartsWith("Esc ") ? bar : ink;
                        g.DrawString(w, f, b, 34, 76 + i * z.Height / rows.Length);
                    }
                if (!size) return;
                // Marimea sagetii si a bossilor, schimbata pe loc pe harta.
                int y = (int)(66 + high) - 126;
                Sizer(g, "Arrow", arrowSize, y, out smaller, out bigger);
                Sizer(g, "Bosses", bossSize, y + 40, out bossSmaller, out bossBigger);
                Sizer(g, "Names", textSize, y + 80, out textSmaller, out textBigger);
            }
        }

        static void Sizer(Graphics g, string name, int now, int y, out Rectangle less, out Rectangle more)
        {
            less = new Rectangle(100, y, 36, 34); more = new Rectangle(202, y, 36, 34);
            Theme.DrawText(g, name, 17, FontStyle.Regular, Theme.Text, new RectangleF(32, y, 68, 34), StringAlignment.Near);
            Theme.DrawText(g, now + "%", 17, FontStyle.Regular, Theme.Text, new RectangleF(136, y, 66, 34), StringAlignment.Center);
            for (int i = 0; i < 2; i++)
            {
                Rectangle b = i == 1 ? more : less;
                bool can = i == 1 ? now < MenuView.MaxArrow : now > MenuView.MinArrow;
                Theme.DrawBox(g, b, 6, Theme.Card, can ? Theme.Orange : Theme.Line);
                int mx = b.X + b.Width / 2, my = b.Y + b.Height / 2;
                using (Pen p = new Pen(can ? Theme.Text : Theme.Edge, 2))
                {
                    g.DrawLine(p, mx - 6, my, mx + 6, my);
                    if (i == 1) g.DrawLine(p, mx, my - 6, mx, my + 6);
                }
            }
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            timer.Stop();
            live.Stop();
            tray.Visible = false;
            tray.Dispose();
            if (iconHandle != IntPtr.Zero) Native.DestroyIcon(iconHandle);
            if (thumb != IntPtr.Zero) Native.DwmUnregisterThumbnail(thumb);
            thumb = IntPtr.Zero;
            base.OnFormClosed(e);
        }

        void LoadConfig()
        {
            try
            {
                if (!File.Exists(cfg)) return;
                string[] a = File.ReadAllText(cfg).Split(';');
                CultureInfo inv = CultureInfo.InvariantCulture;
                double r = double.Parse(a[0], inv), t = double.Parse(a[1], inv), s = double.Parse(a[2], inv);
                int scr = int.Parse(a[3], inv);
                bool hp = a[4].Trim() == "1";
                fromRight = r; fromTop = t; side = s; screenIndex = scr; help = hp;
                haveRegion = side > 0;
                if (a.Length > 5) zoom = Math.Max(1, Math.Min(8, double.Parse(a[5], inv)));
                if (a.Length > 11) auto = a[11].Trim() == "1";
                if (a.Length > 15)
                {
                    preset = Math.Max(1, Math.Min(4, int.Parse(a[12], inv)));
                    spot = Math.Max(-1, Math.Min(8, int.Parse(a[13], inv)));
                    wheelResize = a[14].Trim() == "1"; onTop = a[15].Trim() == "1";
                    if (a.Length > 16) arrowSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, int.Parse(a[16], inv)));
                    if (a.Length > 18) { bossSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, int.Parse(a[17], inv))); bossNames = a[18].Trim() == "1"; }
                    if (a.Length > 19) textSize = Math.Max(MenuView.MinArrow, Math.Min(MenuView.MaxArrow, int.Parse(a[19], inv)));
                }
                else if (a.Length > 9 && double.Parse(a[9], inv) > 0) { preset = 4; spot = -1; }   // fereastra dintr-o versiune mai veche
                if (a.Length > 10)
                {
                    winX = double.Parse(a[7], inv); winY = double.Parse(a[8], inv);
                    winW = double.Parse(a[9], inv); winH = double.Parse(a[10], inv);
                    mapFull = a[6] == "1" || winW <= 0 || winH <= 0;
                }
            }
            catch (Exception) { haveRegion = side > 0; }   // ce s-a citit pana aici ramane bun
        }

        void SaveConfig()
        {
            SyncMenu();
            try
            {
                Directory.CreateDirectory(Path.GetDirectoryName(cfg));
                CultureInfo inv = CultureInfo.InvariantCulture;
                File.WriteAllText(cfg, string.Join(";", new string[] {
                    fromRight.ToString("R", inv), fromTop.ToString("R", inv), side.ToString("R", inv),
                    screenIndex.ToString(inv), help ? "1" : "0", zoom.ToString("R", inv),
                    mapFull ? "1" : "0", winX.ToString("R", inv), winY.ToString("R", inv), winW.ToString("R", inv), winH.ToString("R", inv), auto ? "1" : "0",
                    preset.ToString(inv), spot.ToString(inv), wheelResize ? "1" : "0", onTop ? "1" : "0", arrowSize.ToString(inv), bossSize.ToString(inv), bossNames ? "1" : "0", textSize.ToString(inv) }));
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}
