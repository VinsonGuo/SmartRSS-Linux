# SmartRSS-Linux

This is the download repository for the Linux version of SmartRSS

* [🐧 Download on Flathub](https://flathub.org/en/apps/io.github.vinsonguo.SmartRSS)
* [💻 Download for Linux (GitHub Releases)](https://github.com/VinsonGuo/SmartRSS-Linux/releases)
* [💻 Download for Windows (Microsoft Store)](https://apps.microsoft.com/detail/9n4b5dxrkrm7)
* [🍎 Download for iOS & macOS](https://apps.apple.com/app/smartrss-ai-rss-reader/id6749771900)
* [🤖 Download for Android](https://play.google.com/store/apps/details?id=com.vinsonguo.flutter_rss_reader)

## Installation & Run

### Option 1: Flathub / Flatpak (Recommended)

The Flatpak package includes WPE WebKit and all required runtime libraries, so it works across Ubuntu, Fedora, Arch, SteamOS, and other distributions without manually installing system libraries.

1. Make sure `flatpak` is installed and the Flathub remote is added:

   ```bash
   # Debian / Ubuntu
   sudo apt install flatpak

   # Arch Linux
   # sudo pacman -S flatpak

   # Add Flathub remote
   flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
   ```

2. Install and run directly from [Flathub](https://flathub.org/en/apps/io.github.vinsonguo.SmartRSS):

   ```bash
   flatpak install flathub io.github.vinsonguo.SmartRSS
   flatpak run io.github.vinsonguo.SmartRSS
   ```

   Or, if you downloaded the standalone `SmartRSS-linux-x86_64.flatpak` bundle from [Releases](https://github.com/VinsonGuo/SmartRSS-Linux/releases):

   ```bash
   flatpak install --user SmartRSS-linux-x86_64.flatpak
   flatpak run io.github.vinsonguo.SmartRSS
   ```

   To uninstall later:

   ```bash
   flatpak uninstall io.github.vinsonguo.SmartRSS
   ```

   > **WSL2 note:** If you are running inside WSL2 without `systemd` enabled and see `Could not connect: No such file or directory`, prefix the commands with `dbus-run-session --` (for example `dbus-run-session -- flatpak install --user SmartRSS-linux-x86_64.flatpak`).

---

### Option 2: AppImage

The AppImage is self-contained (includes a relocatable WPE WebKit runtime and desktop integration) and works across distributions with glibc ≥ 2.39 (Ubuntu 24.04+, Fedora 40+, Debian 13+, Arch, SteamOS, etc.).

1. Download `SmartRSS-<version>-x86_64.AppImage` from [Releases](https://github.com/VinsonGuo/SmartRSS-Linux/releases).
2. Either open it with [Gear Lever](https://flathub.org/apps/it.mijorus.gearlever) for desktop integration and automatic `.zsync` delta updates, or run it directly:

   ```bash
   chmod +x SmartRSS-*-x86_64.AppImage
   ./SmartRSS-*-x86_64.AppImage
   ```

   *(If FUSE is unavailable on your system, pass `--appimage-extract-and-run`.)*

---

### Option 3: Portable Archive (`SmartRSS-linux-x64.tar.gz`)

The portable archive requires **GTK 3**, **WPE WebKit 2.0 (≥ 2.50)** (used by the embedded WebView), **libsecret**, **libepoxy**, and **Wayland** runtime libraries on your system.

> **Note:** Distributions that do not ship WPE WebKit 2.50+ in their official repositories (such as Ubuntu 22.04 / 24.04) should use **Option 1 (Flatpak)** instead.

1. Install runtime dependencies:

   ```bash
   # Debian (Testing / Sid)
   sudo apt update
   sudo apt install -y \
     libgtk-3-0 libwpewebkit-2.0-1 libwpe-1.0-1 libwpebackend-fdo-1.0-1 \
     libsecret-1-0 libepoxy0 libwayland-client0

   # Arch Linux
   # sudo pacman -S gtk3 wpewebkit libwpe wpebackend-fdo libsecret libepoxy wayland

   # Fedora
   # sudo dnf install gtk3 wpewebkit libwpe wpebackend-fdo libsecret libepoxy wayland
   ```

2. Extract and run `SmartRSS-linux-x64.tar.gz`:

   ```bash
   mkdir -p smartrss
   tar -xzf SmartRSS-linux-x64.tar.gz -C smartrss
   cd smartrss
   chmod +x smartrss
   ./smartrss
   ```


## Font issues

If you experience text rendering issues with Chinese, Korean, or other languages, please follow these steps to fix them:

### Font Fix Guide

- Go to Settings.
- Open Color & Style.
- Click Font Settings in the top-left corner.
- Select Set Custom Font.
- Choose Noto Sans SC, Noto Sans TC, Noto Sans KR, or any other suitable font.
- Enable Apply Font Globally.


## Screenshots

![ScreenShot_2026-07-16_214954_022.png](screenshots/ScreenShot_2026-07-16_214954_022.png)
![ScreenShot_2026-07-16_215044_164.png](screenshots/ScreenShot_2026-07-16_215044_164.png)
![ScreenShot_2026-07-16_215059_867.png](screenshots/ScreenShot_2026-07-16_215059_867.png)
![ScreenShot_2026-07-16_215203_905.png](screenshots/ScreenShot_2026-07-16_215203_905.png)
![ScreenShot_2026-07-16_215216_771.png](screenshots/ScreenShot_2026-07-16_215216_771.png)
![ScreenShot_2026-07-16_215232_766.png](screenshots/ScreenShot_2026-07-16_215232_766.png)
![ScreenShot_2026-07-16_215245_005.png](screenshots/ScreenShot_2026-07-16_215245_005.png)

--------------

In today's information-rich world, staying updated with your favorite blogs, news sites, and content creators can be overwhelming. That's why I'm excited to introduce **SmartRSS** - an AI-powered RSS reader that revolutionizes how you discover, organize, and consume content across all your devices.

## What Makes SmartRSS Special?

SmartRSS isn't just another RSS reader. It's a comprehensive, cross-platform content aggregation platform designed as a **true platform-agnostic hub**. Access and manage your unified feeds from **any device—be it Android, iOS, macOS, Windows, or Linux**—all through a single, beautifully designed and consistent interface.

### ✨AI Actions

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-57-21-00_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="AI Actions"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/IMG_7338.jpeg" alt="Reading Interface"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>

The platform empowers users to fully customize AI actions through tailored prompts, seamlessly integrating with major AI providers like OpenAI, Anthropic, and Google Cloud AI. By designing precise instructions, users can leverage these services to perform a wide range of custom tasks—such as generating smart summaries, executing accurate translations, extracting key phrases, analyzing sentiments, or even creating structured data from unstructured text. This flexibility ensures that AI workflows are not only efficient and scalable but also perfectly aligned with specific user needs, enabling both technical and non-technical users to harness advanced AI capabilities without constraints.


<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-53-15-36_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Customized AI Actions"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-56-43-67_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="AI Providers"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>

Unlock deeper insights at a glance. Move beyond isolated articles and let our advanced AI analyze your feed. SmartRSS can intelligently group up to 100 articles based on their topics, narratives, or underlying connections.

### 🔄 Universal Sync & Integration

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-54-14-82_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Universal Sync & Integration"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-59-13-21_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Universal Sync & Integration"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>

Never lose an update. SmartRSS serves as the central hub for all your feeds, supporting robust **multi-account synchronization** with virtually any backend service, including:

* **Self-hosted:** FreshRSS, Miniflux
* **Cloud Services:** Feedbin, Bazqux
* **Legacy API:** Google Reader API Compatibility

This makes transition seamless and gives you unparalleled freedom in managing your content sources.

### 🌐 Multi-Platform Content Support

One of SmartRSS's standout features is its extensive platform support. The app seamlessly integrates with:

[//]: # (![Add Feed Interface]&#40;https://vinsonguo.github.io/assets/img/smartrss/IMG_7335.jpeg&#41;)

<img src="https://vinsonguo.github.io/assets/img/smartrss/IMG_7335.jpeg" alt="Add Feed Interface"
style="max-width: 300px; height: auto; display: block; margin: 20px auto; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">


- **Traditional Blogs & Websites** - Classic RSS feeds
- **Medium Publications** - Follow your favorite writers
- **Mastodon Profiles** - Stay connected with the decentralized social web
- **Bluesky Profiles** - Keep up with the newest social platform
- **Substack Newsletters** - Never miss important newsletters
- **YouTube Channels** - Get notified of new videos
- **Reddit Communities** - Track discussions that matter to you

This unified approach means you can follow all your favorite content creators and sources from a single app, regardless of which platform they use.

### 🎨 Personalized Experience

SmartRSS puts customization at your fingertips with extensive theming options:

[//]: # (![Theme Customization]&#40;https://vinsonguo.github.io/assets/img/smartrss/IMG_7336.jpeg&#41;)

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/IMG_7336.jpeg" alt="Theme Customization"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/IMG_7340.jpeg" alt="Theme Customization"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>

- **1000+ Fonts** - Provide 1000+ fonts
- **Dynamic Color Themes** - Choose from 12 beautiful color options
- **Adaptive Color Schemes** - Multiple style options including Tonal Spot, Fidelity, Neutral, Vibrant, and Expressive
- **Smart UI Adaptation** - The interface adapts to your preferences for optimal readability

### 📖 Superior Reading Experience

The app provides a clean, distraction-free reading experience with:

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-55-32-81_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Feeds Hub"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-55-49-67_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Article List"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>

- **Clean Article Layout** - Focus on content without distractions
- **Smart Content Parsing** - Properly formatted articles with images and multimedia
- **Quick Actions** - Easy sharing, bookmarking, and navigation
- **Responsive Design** - Optimized for different screen sizes

### 🚀 Quick Setup & Discovery

Getting started with SmartRSS is incredibly easy. The app includes:

- **Quick Examples** - Pre-configured feeds for popular sites like TechCrunch, Medium, YouTube channels, and more
- **Intelligent Feed Detection** - Just paste a URL and let SmartRSS find the right feed
- **Group Organization** - Organize your feeds into custom categories

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/IMG_7335.jpeg" alt="Feeds Hub"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-55-32-81_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="Feed List"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>


### 🎧 Immersive Audio Experience

Turn reading into listening. SmartRSS features a powerful **built-in audio player** that transforms your content consumption:

* **Custom TTS (Text-to-Speech):** Choose from multiple, high-quality voices and engines to have any article read aloud to you. Fully customizable for speed, pitch, and language.
* **Native Podcast Support:** Subscribe, manage, and play podcast episodes directly within the app, with automatic episode fetching and background playback.
* **Universal Play Queue:** Seamlessly mix and queue articles (via TTS) and podcast episodes into a single, continuous playback list for a unified listening workflow.

<p>
<img src="https://vinsonguo.github.io/assets/img/smartrss/Screenshot_2025-12-24-10-58-50-55_bb53aaa59eb1f897861a3c681a6c04b4.jpg" alt="TTS"
style="max-width: 200px; height: auto; margin: 20px; border-radius: 10px; box-shadow: 0 4px 8px rgba(0,0,0,0.1);">
</p>
---
