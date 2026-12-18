# libreoffice — field notes

## Reading LibreOffice's effective configuration on a host

What LibreOffice reads after every layer (installation `.xcd`, `HKLM\SOFTWARE\Policies\
LibreOffice`, the user's `registrymodifications.xcu`) is visible only through its own
configuration API. The bundled Python reaches it over SSH (`run_powershell`), with no
desktop session:

```python
import uno, officehelper
from com.sun.star.beans import PropertyValue
ctx = officehelper.bootstrap()          # starts a headless soffice
cp = ctx.ServiceManager.createInstanceWithContext(
    "com.sun.star.configuration.ConfigurationProvider", ctx)
a = PropertyValue(); a.Name = "nodepath"; a.Value = "/org.openoffice.Office.Update/Update"
print(cp.createInstanceWithArguments(
    "com.sun.star.configuration.ConfigurationAccess", (a,)).getPropertyValue("Enabled"))
ctx.ServiceManager.createInstanceWithContext("com.sun.star.frame.Desktop", ctx).terminate()
```

Save it as ASCII, run it with `& "$env:ProgramFiles\LibreOffice\program\python.exe"
<file>` from the `program` directory, then stop any `soffice*` left. A
`BootstrapException` (`couldn't connect to pipe`) is a slow start: run it again.
Reading with and without a policy key is the test; writing through
`ConfigurationUpdateAccess` from Python failed with `IllegalArgumentException` also on
unlocked keys, so check the lock in Tools > Options (padlock icon) instead.

## Where the setting names come from

`share\registry\main.xcd` holds the schemas (`oor:component-schema`),
`share\registry\onlineupdate.xcd` the update job and its defaults. In a policy key path
a set element is written `<template>['<name>']`, e.g.
`org.openoffice.Office.Jobs\Jobs\org.openoffice.Office.Jobs:Job['UpdateCheck']\Arguments\AutoCheckEnabled`.
