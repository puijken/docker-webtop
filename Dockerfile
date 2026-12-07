# syntax=docker/dockerfile:1
FROM ghcr.io/linuxserver/baseimage-selkies:fedora44

# set version label
ARG BUILD_DATE
ARG VERSION
LABEL build_version="Linuxserver.io version:- ${VERSION} Build-date:- ${BUILD_DATE}"
LABEL maintainer="thelamer"

# title
ENV TITLE="Fedora KDE" \
    PIXELFLUX_WAYLAND=true \
    QT_QPA_PLATFORMTHEME=kde

RUN \
  echo "**** add icon ****" && \
  curl -o \
    /usr/share/selkies/www/icon.png \
    https://raw.githubusercontent.com/linuxserver/docker-templates/master/linuxserver.io/img/webtop-logo.png && \
  echo "**** install packages ****" && \
  dnf install -y --setopt=install_weak_deps=False --best \
    aurorae \
    breeze-icon-theme \
    cargo \
    chromium \
    dolphin \
    kde-gtk-config \
    kde-settings-pulseaudio \
    kde-wallpapers \
    kdialog \
    kfind \
    kmenuedit \
    konsole5 \
    kvantum \
    kwrite \
    papirus-icon-theme \
    pipewire \
    plasma-breeze \
    plasma-desktop \
    plasma-discover \
    plasma-discover-packagekit \
    plasma-systemmonitor \
    qt5-qtscript \
    wireplumber \
    xdg-desktop-portal \
    xdg-desktop-portal-kde \
    xdg-user-dirs \
    xhost \
    xorg-x11-server-Xwayland \
    xsettingsd && \
  cargo install \
    wl-clipboard-rs-tools && \
  echo "**** replace wl-clipboard with rust ****" && \
  mv \
    /config/.cargo/bin/wl-* \
    /usr/bin/ && \
  echo "**** application tweaks ****" && \
  sed -i \
    's#^Exec=[^ ]*#Exec=/usr/local/bin/wrapped-chromium#g' \
    /usr/share/applications/chromium-browser.desktop && \
  setcap -r \
    /usr/sbin/kwin_wayland && \
  ln -s \
    /usr/sbin/qdbus-qt6 \
    /usr/sbin/qdbus6 && \
  echo "**** kde tweaks ****" && \
  rm -f \
    /etc/xdg/autostart/at-spi-dbus-bus.desktop \
    /etc/xdg/autostart/gmenudbusmenuproxy.desktop \
    /etc/xdg/autostart/polkit-kde-authentication-agent-1.desktop \
    /etc/xdg/autostart/powerdevil.desktop \
    /usr/share/dbus-1/system-services/org.freedesktop.UDisks2.service && \
  sed -i \
    -e '/^InputMethod/d' \
    -e '/^VirtualKeyboardEnabled/d' \
    /usr/share/kde-settings/kde-profile/default/xdg/kwinrc && \
  echo "**** cleanup ****" && \
  dnf autoremove -y && \
  dnf clean all && \
  rm -rf \
    /config/.cargo \
    /config/.cache \
    /tmp/*

# add local files
COPY /root /
COPY --from=ghcr.io/linuxserver/selkies-layers:amd64-fedora44-kwin / /

# ports and volumes
EXPOSE 3001
VOLUME /config

# ---- fork (see FORK.md) ----
# Everything the fork changes is in this appended block, so upstream merges stay conflict-free.
# The image is flattened afterwards by flatten.sh, which is what makes the removals below count.
RUN \
  echo "**** fork: vendor repos ****" && \
  rpm --import https://packages.microsoft.com/keys/microsoft.asc && \
  rpm --import https://dl.google.com/linux/linux_signing_key.pub && \
  rpm --import https://brave-browser-rpm-release.s3.brave.com/brave-core.asc && \
  printf '[vscode]\nname=VS Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc\n' \
    > /etc/yum.repos.d/vscode.repo && \
  printf '[microsoft-edge]\nname=Microsoft Edge\nbaseurl=https://packages.microsoft.com/yumrepos/edge\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc\n' \
    > /etc/yum.repos.d/microsoft-edge.repo && \
  printf '[google-chrome]\nname=Google Chrome\nbaseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64\nenabled=1\ngpgcheck=1\ngpgkey=https://dl.google.com/linux/linux_signing_key.pub\n' \
    > /etc/yum.repos.d/google-chrome.repo && \
  printf '[brave-browser]\nname=Brave Browser\nbaseurl=https://brave-browser-rpm-release.s3.brave.com/x86_64\nenabled=1\ngpgcheck=1\ngpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc\n' \
    > /etc/yum.repos.d/brave-browser.repo && \
  echo "**** fork: apps (ffmpeg-libs from RPM Fusion: Fedora's own ffmpeg lacks H.264/HEVC) ****" && \
  dnf install -y --setopt=install_weak_deps=False --best --allowerasing \
    brave-browser \
    code \
    ffmpeg-libs \
    google-chrome-stable \
    microsoft-edge-stable \
    mpv \
    qimgv && \
  echo "**** fork: launchers through the --no-sandbox wrappers ****" && \
  grep -l /usr/bin/google-chrome-stable /usr/share/applications/*.desktop | xargs sed -i \
    's#/usr/bin/google-chrome-stable#/usr/local/bin/wrapped-chrome#g' && \
  grep -l /usr/bin/microsoft-edge-stable /usr/share/applications/*.desktop | xargs sed -i \
    's#/usr/bin/microsoft-edge-stable#/usr/local/bin/wrapped-edge#g' && \
  grep -l /usr/bin/brave-browser-stable /usr/share/applications/*.desktop | xargs sed -i \
    's#/usr/bin/brave-browser-stable#/usr/local/bin/wrapped-brave#g' && \
  grep -l /usr/share/code/code /usr/share/applications/*.desktop | xargs sed -i \
    's#/usr/share/code/code#/usr/local/bin/wrapped-code#g' && \
  echo "**** fork: drop what this desktop never uses ****" && \
  echo "**** (and the legacy i965 VA-API driver: init-video forces it whenever it loads, iHD encodes faster and sharper) ****" && \
  echo "**** (keep the base's python/perl: selkies' venv used system site-packages until 2.3.0; see FORK.md) ****" && \
  echo "**** (keep git-core for VS Code, and libglvnd-gles: libepoxy, gstgl and mpv's libplacebo dlopen it) ****" && \
  echo "**** (keep cpp: Plasma's plasma-setup-xwayland runs xrdb without -nocpp) ****" && \
  rpm -qa --qf '%{NAME}\n' | grep -E '^(python3|perl)' | xargs dnf mark -y user && \
  dnf mark -y user cpp git-core libglvnd-gles && \
  dnf install -y --setopt=install_weak_deps=False \
    glibc-langpack-en && \
  dnf remove -y \
    $(rpm -qa --qf '%{NAME}\n' | grep -- '-devel$') \
    cargo \
    chromium \
    cmake \
    containerd \
    cups \
    cups-filters \
    docker-cli \
    docker-compose \
    dunst \
    foot \
    gcc \
    gcc-c++ \
    git \
    git-core-doc \
    glibc-all-langpacks \
    glibc-langpack-nl \
    glibc-locale-source \
    gtk4 \
    kde-wallpapers \
    kfind \
    kvantum \
    kwrite \
    labwc \
    libva-intel-driver \
    libva-nvidia-driver \
    mesa-va-drivers-freeworld \
    moby-engine \
    openbox \
    papirus-icon-theme \
    plasma-discover \
    plasma-discover-packagekit \
    plasma-systemmonitor \
    qt5-qtscript \
    runc \
    st \
    vulkan-tools \
    xfconf \
    xorg-x11-drv-amdgpu \
    xorg-x11-drv-ati \
    xorg-x11-drv-intel \
    xorg-x11-drv-nouveau \
    xorg-x11-drv-qxl \
    xorg-x11-fonts-100dpi \
    xorg-x11-fonts-75dpi \
    xorg-x11-server-Xorg \
    xorg-x11-server-Xvfb \
    xterm && \
  dnf autoremove -y && \
  echo "**** fork: English only ****" && \
  find /usr/share/locale -mindepth 1 -maxdepth 1 \
    ! -name 'en*' ! -name locale.alias -exec rm -rf {} + && \
  find /opt/google/chrome/locales /opt/microsoft/msedge/locales /opt/brave.com/brave/locales \
    /usr/share/code/locales -name '*.pak' ! -name 'en-US*' ! -name 'en-GB*' -delete && \
  echo "**** fork: Vulkan drivers for Intel (anv) and software (lavapipe) only ****" && \
  for d in asahi broadcom dzn freedreno intel_hasvk nouveau panfrost powervr_mesa radeon virtio; do \
    rm -f /usr/share/vulkan/icd.d/${d}_icd.*.json /usr/lib64/libvulkan_${d}.so; \
  done && \
  rm -rf /usr/share/doc/* && \
  dnf clean all && \
  rm -rf \
    /config/.cache \
    /tmp/*
