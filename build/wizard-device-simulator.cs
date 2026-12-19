// Test-only executables. Both adb.exe and fastboot.exe are compiled from this file.
using System;
using System.IO;
using System.Diagnostics;
class WizardDeviceSimulator {
 static string scenario, statePath, logPath;
 static string[] state;
 static bool Unlocked { get {return state[1]=="true";} set {state[1]=value?"true":"false";} }
 static void Save(){File.WriteAllLines(statePath,state);}
 static int Main(string[] a){
  scenario=Environment.GetEnvironmentVariable("OP6_WIZARD_CASE");
  statePath=Environment.GetEnvironmentVariable("OP6_WIZARD_STATE");
  logPath=Environment.GetEnvironmentVariable("OP6_WIZARD_CALLS");
  state=File.ReadAllLines(statePath);
  string tool=Path.GetFileNameWithoutExtension(Process.GetCurrentProcess().MainModule.FileName);
  File.AppendAllText(logPath,tool+" "+String.Join(" ",a)+"\n");
  if(scenario=="timeout") {Console.Error.WriteLine("partial-output-before-timeout"); System.Threading.Thread.Sleep(10000); return 0;}
  if(tool=="adb") return Adb(a);
  return Fastboot(a);
 }
 static int Adb(string[] a){
  if(a.Length>0 && a[0]=="devices"){
   int queries=Int32.Parse(state[2])+1; state[2]=queries.ToString();
   if(queries>1 && (state[0]=="unauthorized" || state[0]=="offline" || (state[0]=="missing" && scenario=="recover-missing"))) state[0]="adb";
   Save(); Console.WriteLine("List of devices attached");
   string value=state[0];
   if(value=="adb") Console.WriteLine("TEST123\tdevice product:enchilada model:ONEPLUS_A6003");
   if(value=="other-adb") Console.WriteLine("OTHER\tdevice product:enchilada model:ONEPLUS_A6003");
   if(value=="unauthorized" || value=="offline" || value=="recovery" || value=="sideload") Console.WriteLine("TEST123\t"+value);
   if(value=="multiple") {Console.WriteLine("TEST123\tdevice"); Console.WriteLine("OTHER\tdevice");}
   if(value=="network") Console.WriteLine("192.0.2.2:5555\tdevice");
   return 0;
  }
  string cmd=String.Join(" ",a);
  if(a.Length==4 && a[0]=="-s" && a[1]=="TEST123" && a[2]=="shell" && a[3].Contains("OP6_PARTITION")) {
   if(scenario=="unsupported-android-denied") {Console.Error.WriteLine("cat: size: Permission denied"); return 1;}
   Console.WriteLine("OP6_PARTITION boot_a "+(scenario=="unsupported-cache-bad-size"?"32768":"131072")+" sde11");
   Console.WriteLine("OP6_PARTITION dtbo_a 16384 sde18\nOP6_PARTITION vbmeta_a 128 sde17");
   if(scenario=="android-evidence-serial-change") {state[0]="other-adb"; Save();}
  }
  else if(cmd=="-s TEST123 shell getprop ro.product.model") Console.WriteLine(scenario=="wrong-model"?"ONEPLUS A6013":"ONEPLUS A6003");
  else if(cmd=="-s TEST123 shell getprop ro.product.device") Console.WriteLine(scenario=="wrong-model"?"fajita":"enchilada");
  else if(cmd=="-s TEST123 reboot bootloader") {state[0]=scenario=="serial-change"?"other-fastboot":"fastboot"; Save();}
  else {Console.Error.WriteLine("unexpected adb command"); return 1;}
  return 0;
 }
 static int Fastboot(string[] a){
  if(a.Length==1 && a[0]=="devices"){
   if(state[0]=="fastboot") Console.WriteLine("TEST123\tfastboot");
   if(state[0]=="other-fastboot") Console.WriteLine("OTHER\tfastboot");
   return 0;
  }
  if(a.Length<3 || a[0]!="-s" || a[1]!="TEST123" || state[0]!="fastboot") {Console.Error.WriteLine("wrong simulator transport");return 1;}
  string cmd=String.Join(" ",a,2,a.Length-2);
  if(scenario.StartsWith("unsupported-") && (cmd=="getvar partition-size:boot_a" || cmd=="getvar partition-size:dtbo_a" || cmd=="getvar partition-size:vbmeta_a")) {
   Console.Error.WriteLine(cmd+" FAILED (remote: 'GetVar Variable Not found')"); return 0;
  }
  if(cmd=="getvar product") Console.Error.WriteLine("product: "+(scenario=="platform"?"wrong":"sdm845"));
  else if(cmd=="oem device-info") Console.Error.WriteLine("Device unlocked: "+(Unlocked?"true":"false"));
  else if(cmd=="getvar current-slot") Console.Error.WriteLine("current-slot: b");
  else if(cmd=="getvar partition-size:boot_a") {
   string size="0x4000000";
   if(scenario=="boot-decimal") size="67108864";
   if(scenario=="boot-padded") size="0X0000000004000000";
   if(scenario=="boot-small") size="0x1000000";
   if(scenario=="boot-zero") size="0x0";
   if(scenario=="boot-malformed") size="0x4000000junk";
   if(scenario=="boot-overflow") size="0x10000000000000000";
   if(scenario=="boot-query-failed-zero") {Console.Error.WriteLine("FAILED (remote: 'permission denied')");return 0;}
   Console.Error.WriteLine("(bootloader) partition-size:boot_a: "+size);
   if(scenario=="boot-duplicate") Console.Error.WriteLine("partition-size:boot_a: 0x1000000");
  }
  else if(cmd=="getvar partition-size:userdata") Console.Error.WriteLine("partition-size:userdata: "+(scenario=="capacity"?"0x100000":"0x200000000"));
  else if(cmd=="getvar partition-size:dtbo_a") Console.Error.WriteLine("partition-size:dtbo_a: "+(scenario=="bad-repair-partition"?"0x0":scenario=="dtbo-wrong-size"?"0x1000000":"0x800000"));
  else if(cmd=="getvar partition-size:vbmeta_a") Console.Error.WriteLine("partition-size:vbmeta_a: "+(scenario=="vbmeta-small"?"0x1":"0x10000"));
  else if(cmd=="oem unlock") {Unlocked=true; Save(); Console.WriteLine("OKAY unlock confirmation simulated");}
  else if(cmd=="reboot") {state[0]=scenario=="boot-returns-fastboot"?"fastboot":scenario=="unsupported-fastboot"?"adb":"ubuntu"; Save(); Console.WriteLine("OKAY");}
  else if(cmd.StartsWith("flash boot_a ") && scenario=="zero-exit-flash-failure") {Console.Error.WriteLine("FAILED (remote: 'write failed')"); return 0;}
  else if(cmd.StartsWith("flash boot_a ") && scenario=="disconnect") {state[0]="missing"; Save(); Console.WriteLine("OKAY");}
  else if(cmd.StartsWith("flash userdata ") && scenario=="flash-failure") {Console.Error.WriteLine("FAILED simulated rootfs transfer"); return 1;}
  else if(cmd=="erase dtbo_a" && scenario=="dtbo-erase-broken") {Console.Error.WriteLine("FAILED erase unsupported on this firmware"); return 1;}
  else if(cmd.StartsWith("flash dtbo_a ")) {
   byte[] bytes=File.ReadAllBytes(a[4]);
   if(bytes.Length!=8388608 || Array.Exists(bytes, x => x!=0)) {Console.Error.WriteLine("FAILED DTBO must contain exactly 8MiB zeros");return 1;}
   if(scenario=="dtbo-write-failure") {Console.Error.WriteLine("FAILED simulated dtbo");return 0;}
   Console.WriteLine("OKAY zero DTBO");
  }
  else if(cmd.StartsWith("flash vbmeta_a ") && scenario=="repair-failure") {Console.Error.WriteLine("FAILED simulated vbmeta transfer"); return 1;}
  else if(cmd.StartsWith("flash ") || cmd.StartsWith("erase ") || cmd=="--set-active=a") Console.WriteLine("OKAY");
  else {Console.Error.WriteLine("unexpected fastboot command: "+cmd);return 1;}
  return 0;
 }
}
