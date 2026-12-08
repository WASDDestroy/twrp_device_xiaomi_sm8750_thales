# TWRP device tree for Xiaomi SM8750

> [!note]
> This is a *forked* repository. Original repo: https://github.com/YuKongA/twrp_device_xiaomi_sm8750_thales

## Features

- [X] ADB
- [X] Decryption
- [X] Display
- [X] Fasbootd
- [X] Flashing
- [X] MTP
- [X] Sideload
- [X] USB-OTG
- [X] Vibrator
  - [X] dada/haotian linear haptics
- [X] WLAN

## Build it yourself
* [TWRP-Test/platform_manifest_twrp_aosp](https://github.com/TWRP-Test/platform_manifest_twrp_aosp)

> [!warning]
> I'm using my customized bootable/recovery repo 
> so the [Actions Workflow](https://github.com/WASDDestroy/twrp_device_xiaomi_sm8750_thales/blob/twrp-16.0/.github/workflows/build.yml)
> will never produce the same artifact with this release.
> See my [Android Bootable Recovery - xiaomi branch](https://github.com/WASDDestroy/android_bootable_recovery/tree/xiaomi)
> for more information.
>
> To build it yourself, sync the super project with default config, 
> clone the device tree, and finally clone the customized recovery repo. Then start the normal building process.

