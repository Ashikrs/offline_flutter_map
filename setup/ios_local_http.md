# Local HTTP during iOS development

For localhost development only, add the following keys inside the app target's `ios/Runner/Info.plist` root `<dict>` if required by ATS:

```xml
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsLocalNetworking</key>
  <true/>
</dict>
```

On some real-device setups using an IP-literal LAN address, a development-only exception may still be necessary. Prefer local HTTPS or a development proxy with a trusted certificate. Do not ship permissive ATS settings to production.
