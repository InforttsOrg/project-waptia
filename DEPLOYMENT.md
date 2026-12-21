# Waptia web deployment

The public root at `waptia.infortts.site` remains the public catalog entry point and hosts the existing Pages Functions used by update and download routes. The Flutter store UI is deployed at `console.waptia.infortts.site`.

The workflow deploys `main` as a preview and uses `live` as the Pages production branch. The console custom domain is configured only from `live`; the public root stays attached to its current Pages project.
