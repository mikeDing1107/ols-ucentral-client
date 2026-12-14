FROM debian:bullseye

RUN printf 'deb http://archive.debian.org/debian bullseye main contrib non-free\ndeb http://archive.debian.org/debian bullseye-updates main contrib non-free\ndeb http://archive.debian.org/debian-security bullseye-security main contrib non-free\n' > /etc/apt/sources.list
RUN echo "uCentral client support"
RUN apt-get update && apt-get install --no-install-recommends -y \
  libev4 \
  openssh-client \
  ca-certificates \
  procps \
  curl \
  libjsoncpp-dev \
  busybox \
  && rm -rf /var/lib/apt/lists/*

RUN ln -s /bin/busybox /usr/local/bin/nslookup
RUN ln -s /bin/busybox /usr/local/bin/traceroute

RUN useradd -ms /bin/bash admin
# rtty terminal login credential (container admin account); keep in sync
# with ADMIN_PASSWD in ucentral-client.sh.
RUN echo 'admin:admin' | chpasswd

COPY /ucentral-client /usr/local/bin/ucentral-client
COPY /rtty /usr/local/bin/
COPY /lib* /usr/local/lib/

COPY /version.jso[n] /etc/
COPY /schema.jso[n] /etc/
COPY /ucentral-client.versio[n] /etc/ucentral-client.version
COPY /buildtim[e] /etc/buildtime
RUN ldconfig
RUN ls -l /usr/local/bin/ucentral-client

ENTRYPOINT ["/usr/local/bin/ucentral-client"]