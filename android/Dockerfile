# Builds the app and runs the unit tests: podman build --platform linux/amd64 android
# amd64 because the Android build tools (aapt2) are not published for Linux on ARM.
FROM --platform=linux/amd64 eclipse-temurin:17-jdk
ENV ANDROID_HOME=/opt/android-sdk GRADLE_VERSION=8.9
RUN apt-get update && apt-get install -y --no-install-recommends unzip curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip -o /tmp/g.zip \
    && unzip -q /tmp/g.zip -d /opt && ln -s /opt/gradle-${GRADLE_VERSION}/bin/gradle /usr/local/bin/gradle \
    && rm /tmp/g.zip
RUN mkdir -p $ANDROID_HOME/cmdline-tools \
    && curl -fsSL https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip -o /tmp/c.zip \
    && unzip -q /tmp/c.zip -d $ANDROID_HOME/cmdline-tools && mv $ANDROID_HOME/cmdline-tools/cmdline-tools $ANDROID_HOME/cmdline-tools/latest \
    && rm /tmp/c.zip \
    && yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager --licenses >/dev/null \
    && $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-35" "build-tools;34.0.0" "platform-tools"
WORKDIR /app
COPY . .
# the cache mount keeps downloaded libraries between builds
RUN --mount=type=cache,target=/root/.gradle,sharing=locked gradle --no-daemon testDebugUnitTest assembleDebug
