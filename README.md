# Noor — Daily Ibadah (GitHub to iOS `.ipa`)

This repository automatically builds an unsigned **`Noor-Ibadah.ipa`** file using GitHub Actions (macOS + Xcode + Capacitor) — no Mac required.

## How to Build Your `.ipa` on GitHub

1. **Create a new repository** on [github.com](https://github.com/new) (e.g., `noor-ibadah`).
2. **Unzip `noor-github-ipa.zip`** on your computer and upload all files (including the hidden `.github` folder) to your new repository.
   - *Tip:* On Mac/Windows, press `Cmd+Shift+.` (Mac) or enable **Hidden items** (Windows) so you don't miss the `.github` folder.
3. Open the **Actions** tab in your GitHub repository — the **Build iOS IPA (Noor Ibadah)** workflow will run automatically (takes ~3–5 minutes).
4. Once it turns green, click the completed run and download **`Noor-Ibadah-IPA`** under **Artifacts** to get `Noor-Ibadah.ipa` (ready for AltStore, SideStore, Sideloadly, or TrollStore).
