using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static void Main()
    {
        string folder = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(folder, "Gnilusha.ps1");
        string powerShell = Path.Combine(
            Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        try
        {
            using (Process mascot = Process.Start(new ProcessStartInfo
            {
                FileName = powerShell,
                Arguments = "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"",
                WorkingDirectory = folder,
                UseShellExecute = false,
                CreateNoWindow = true,
                WindowStyle = ProcessWindowStyle.Hidden
            }))
            {
                mascot.WaitForExit();
                if (mascot.ExitCode != 0)
                    ShowError("Run Start.cmd to see the error.");
            }
        }
        catch (Exception error)
        {
            ShowError(error.Message);
        }
    }

    private static void ShowError(string detail)
    {
        MessageBox.Show("Gnilusha could not start. " + detail,
                        "Gnilusha", MessageBoxButtons.OK, MessageBoxIcon.Error);
    }
}