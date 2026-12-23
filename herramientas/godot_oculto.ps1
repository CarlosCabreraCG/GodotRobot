# Ejecuta Godot con render real en un escritorio de Windows oculto:
# no muestra ventanas ni quita el foco al usuario.
# Uso: powershell -ExecutionPolicy Bypass -File herramientas/godot_oculto.ps1 [-Limite 60] -Argumentos "--script res://x.gd"
param([string]$Argumentos = "", [int]$Limite = 60)
$raiz = Split-Path $PSScriptRoot -Parent
$exe = Join-Path (Split-Path $raiz -Parent) "Godot_v4.7.1-stable_win64.exe"
$registro = Join-Path $env:TEMP ("godot_oculto_{0}.log" -f [guid]::NewGuid().ToString("N"))
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Text;
public static class Oculto {
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
  struct SI { public int cb; public string r; public string desk; public string title; public int x,y,xs,ys,xc,yc,fa,fl; public short sw,cb2; public IntPtr r2,i,o,e; }
  [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr p,t; public int pid,tid; }
  [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr CreateDesktopW(string n, IntPtr d, IntPtr m, int f, uint a, IntPtr s);
  [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr h);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool CreateProcessW(string a, StringBuilder c, IntPtr p, IntPtr t, bool h, uint f, IntPtr e, string d, ref SI s, out PI i);
  [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
  [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out int c);
  [DllImport("kernel32.dll")] static extern bool TerminateProcess(IntPtr h, uint c);
  [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
  public static int Ejecutar(string cmd, string dir, int seg) {
    string n = "GodotOculto" + Guid.NewGuid().ToString("N");
    IntPtr d = CreateDesktopW(n, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
    if (d == IntPtr.Zero) throw new System.ComponentModel.Win32Exception();
    try {
      SI s = new SI(); s.cb = Marshal.SizeOf(typeof(SI)); s.desk = n; PI p;
      if (!CreateProcessW(null, new StringBuilder(cmd), IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero, dir, ref s, out p)) throw new System.ComponentModel.Win32Exception();
      int c;
      if (WaitForSingleObject(p.p, (uint)seg * 1000) != 0) { TerminateProcess(p.p, 124); WaitForSingleObject(p.p, 5000); c = 124; }
      else GetExitCodeProcess(p.p, out c);
      CloseHandle(p.t); CloseHandle(p.p); return c;
    } finally { CloseDesktop(d); }
  }
}
"@
$orden = '"{0}" --path "{1}" --audio-driver Dummy --log-file "{2}" {3}' -f $exe, $raiz, $registro, $Argumentos
$codigo = [Oculto]::Ejecutar($orden, $raiz, $Limite)
if (Test-Path $registro) { Get-Content $registro -Encoding UTF8; Remove-Item $registro }
if ($codigo -eq 124) { Write-Output "Tiempo limite agotado: proceso cerrado." }
exit $codigo
