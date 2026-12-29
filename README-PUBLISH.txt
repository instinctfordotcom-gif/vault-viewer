Install site: three project pages
=================================

Drop these files into the root of the `instinctfordcom-gif/vault-viewer` repo,
keeping the paths exactly as they are here:

  index.html                     the new root: three windows, one per game
  kin/index.html                 Kin project page
  wars/index.html                Wars project page
  sleeve/index.html              Sleeve project page
  all.html                       the previous all-builds page, kept so nothing is lost
  assets/icons/*.png             launcher icons taken out of the APKs themselves
  assets/shots/*.jpg             Wars screenshots, captured from the real build

Nothing here overwrites an existing file except index.html, which is the page
being replaced. kin.html, kin-audio.html and api.html are untouched and still work.

The pages use absolute paths under /vault-viewer/ (for example
/vault-viewer/assets/icons/kin.png), which is how the existing site already
addresses itself on GitHub Pages.

Coordination note: tools/publish_install_page.sh in the kin repo rewrites
kin.html on every Kin publish. It does not touch kin/index.html, so this page
will not be flattened by the next build. If you want the Kin version on
kin/index.html to track publishes later, that script needs one more step.

Install buttons
  Kin     /vault-viewer/kin/kin-0.1.6c.apk   (already in the repo)
  Wars    Drive link, file id 1XQtzgmC85XCmDWQD7ophV7LrKI7fIl_S
          shared anyone-with-link; verified anonymously on 29 Dec 2026:
          20,360,757 bytes, sha256 b39cf46339b86ed40acbdf709de6f73e9cf6379e056ddc0bd501eaf7ff65d5e8
  Sleeve  Drive link, file id 1sgigDJBuf13F_DBU1q9OmxZzw15XoXRY (already public)

If you would rather host the Wars APK in the repo instead of Drive, drop
wars-1.13.255.apk into wars/ and change the install href to
/vault-viewer/wars/wars-1.13.255.apk.
