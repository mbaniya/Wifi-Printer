# Development changelog

## 0.9.0 build 6, unreleased — 19 December 2026

- [20f1d62](https://github.com/mbaniya/Wifi-Printer/commit/20f1d6272121259bdb46b26caf77384feafe1e28) adds Android IPP acknowledgement parsing, shared queue validation, original and extended transport tests, lint, dependency evidence and artifact checks.
- [bf40c71](https://github.com/mbaniya/Wifi-Printer/commit/bf40c710a8436669a3edff32cf4cff891669aa61) adds persistent Android print protection, iOS queue validation, one-copy safeguards, PCL/PostScript and shared raster preflight, independent PDF assertions, batch limits and theme/permission fixes.
- Follow-up changes bind the individual iOS selection to its access context, identify the earlier Android destination after an uncertain print, select installed Android build tools and exercise an iPhone Simulator launch. See [PR 13 history](https://github.com/mbaniya/Wifi-Printer/pull/13/commits).
- Android package org.wifiprinter.mobile and iOS com.mbaniya.PrintConf with its Share extension are unchanged. No production release, signing-key rotation or public download change.
