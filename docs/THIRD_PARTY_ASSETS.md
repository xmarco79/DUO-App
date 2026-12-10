# Third-party visual assets

## OpenMoji

The OpenMoji sticker catalogue uses artwork from the OpenMoji project.

**Attribution:** All emojis designed by OpenMoji – the open-source emoji and icon project.

**License:** Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0).

**Project:** https://openmoji.org  
**Source:** https://github.com/hfg-gmuend/openmoji  
**License text:** https://creativecommons.org/licenses/by-sa/4.0/

The build workflow fetches the pinned OpenMoji 17.0.0 catalogue and 72×72 PNG artwork, then bundles them into the APK as Flutter assets. Sticker browsing and display therefore work offline after installation; no OpenMoji image URL is requested at runtime. The app's OpenMoji sticker picker also displays this attribution. If OpenMoji artwork is adapted and distributed, the adapted artwork must retain the applicable ShareAlike license and attribution.


## mssgs animated sticker packs

The animated sticker picker bundles selected animated sticker packs from mssgs-stickers.com into the APK. The source explicitly permits use in apps and games, including commercial and non-commercial projects, provided the credit is displayed.

**Required credit:** Stickers by mssgs-stickers.com

**Source and licence:** https://mssgs-stickers.com/  
**Pack downloads:** https://mssgs-stickers.com/packs

The build converts the source APNG files to optimized animated WebP files and stores them as Flutter assets. Sticker browsing, preview, sending, and rendering use bundled assets; no source-site request is made while using the sticker picker.
