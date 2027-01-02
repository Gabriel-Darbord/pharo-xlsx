# LibreOffice without its window, at one version, which computes the formulas of each workbook again.
#
#   docker build --tag xlsx-libreoffice checks/libreoffice
#   docker run --rm --volume FOLDER:/work xlsx-libreoffice --convert-to xlsx --outdir /work/computed /work/*.xlsx
FROM debian:13.2-slim

ARG VERSION=26.8.4.1
ARG TARGETARCH

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl faketime libcairo2 libcups2t64 libdbus-1-3 libfontconfig1 \
        libglib2.0-0t64 libnspr4 libnss3 libx11-6 libx11-xcb1 libxext6 \
        libxinerama1 libxml2 libxrandr2 libxrender1 libxslt1.1 \
    && rm -rf /var/lib/apt/lists/*

# The mirrors have the last versions, without the number of the build. The archive has all of them, and is
# out of order at times. The hash of each file was computed when the version was chosen.
RUN set -e; \
    case "$TARGETARCH" in \
        arm64) folder=aarch64; machine=aarch64; \
            hash=8e9b795a09cd27ada8c588e2427485b6fa69d2bd672a733f0811e798b949bc86 ;; \
        *) folder=x86_64; machine=x86-64; \
            hash=85f94dd96f82406b84270e3818666ef3a906a5963105fcf4c8e7724d3e6bff75 ;; \
    esac; \
    site=documentfoundation.org/libreoffice; release=${VERSION%.*}; \
    mkdir /tmp/office; cd /tmp/office; \
    for url in \
        "https://download.$site/stable/$release/deb/$folder/LibreOffice_${release}_Linux_${machine}_deb.tar.gz" \
        "https://downloadarchive.$site/old/$VERSION/deb/$folder/LibreOffice_${VERSION}_Linux_${machine}_deb.tar.gz"; \
    do \
        if curl -fsSL --retry 3 -o office.tar.gz "$url"; then break; fi; \
    done; \
    echo "$hash  office.tar.gz" | sha256sum -c -; \
    tar xzf office.tar.gz --strip-components=1; \
    dpkg -i DEBS/*.deb; \
    ln -s /opt/libreoffice*/program/soffice /usr/local/bin/soffice; \
    cd /; rm -rf /tmp/office

COPY registrymodifications.xcu /settings/

# The clock stands still at the time that XLSXComputationCheckRun gives to the library, in UTC.
ENV NOW="2019-10-25 10:43:55"

# Any user can run it: the profile is new each time, and has the settings.
ENV HOME=/tmp
ENTRYPOINT ["sh", "-c", "mkdir -p /tmp/profile/user && cp /settings/* /tmp/profile/user/ && exec faketime -f \"$NOW\" soffice -env:UserInstallation=file:///tmp/profile --headless --norestore \"$@\"", "soffice"]
