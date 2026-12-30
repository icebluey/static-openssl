#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022

set -euo pipefail

. /opt/rh/gcc-toolset-15/enable

_build_zlib() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _zlib_ver="$(wget -qO- 'https://github.com/madler/zlib/releases' | grep -i 'zlib/releases/tag/v' | sed 's|"|\n|g' | grep -i 'zlib/releases/tag/v' | sed 's|.*[Vv]||g' | sort -V | tail -n 1)"
    wget -c -t 9 -T 9 "https://github.com/madler/zlib/releases/download/v${_zlib_ver}/zlib-${_zlib_ver}.tar.gz"
    tar -xof zlib-*.tar.*
    sleep 1
    rm -f zlib-*.tar*
    cd zlib-*
    ./configure --prefix=/usr --libdir=/usr/lib64 --includedir=/usr/include --64
    make -j$(nproc --all) all
    rm -fr /tmp/zlib
    make DESTDIR=/tmp/zlib install
    cd /tmp/zlib
    find usr/lib64/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs -r -I '{}' strip '{}'
    /bin/rm -f /usr/lib64/libz.so
    /bin/rm -f /usr/lib64/libz.so*
    /bin/rm -f /usr/lib64/libz.a
    /bin/rm -f /usr/include/zconf.h /usr/include/zlib.h
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/zlib
    /sbin/ldconfig
	export _zlib_ver
}
_build_zlib

/sbin/ldconfig
CC=gcc; export CC
CXX=g++; export CXX
set -euo pipefail
_tmp_dir="$(mktemp -d)"
cd "${_tmp_dir}"
_openssl_ver="$(wget -qO- 'https://openssl-library.org/source/index.html' | grep 'openssl-4\.1\.' | sed 's|"|\n|g' | sed 's|/|\n|g' | grep -i '^openssl-4\.1\..*\.tar\.gz$' | cut -d- -f2 | sed 's|\.tar.*||g' | sort -V | uniq | tail -n 1)"
wget -c -t 9 -T 9 https://github.com/openssl/openssl/releases/download/openssl-${_openssl_ver}/openssl-${_openssl_ver}.tar.gz
tar -xof openssl-*.tar*
rm -f openssl-*.tar*
cd openssl-*
sed '/install_docs:/s| install_html_docs||g' -i Configurations/unix-Makefile.tmpl
HASHBANGPERL=/usr/bin/perl
./Configure \
--prefix=/usr \
--libdir=/usr/lib64 \
--openssldir=/etc/ssl \
enable-zlib no-zstd no-brotli \
enable-argon2 enable-tls1_3 no-threads \
enable-camellia enable-seed \
enable-rfc3779 enable-sctp enable-cms \
enable-dsa enable-ec enable-ech enable-ecx \
enable-ec_nistp_64_gcc_128 \
enable-poly1305 enable-quic \
enable-ml-kem enable-ml-dsa enable-slh-dsa \
enable-md2 enable-rc5 \
no-mdc2 no-ec2m no-ktls \
no-sm2 no-sm2-precomp no-sm3 no-sm4 \
no-module no-dso \
-static linux-x86_64 '-DDEVRANDOM="\"/dev/urandom\""'
perl configdata.pm --dump
make -j$(nproc --all) all
rm -fr /tmp/openssl
make DESTDIR=/tmp/openssl install_sw
cd /tmp/openssl
sed 's|http://|https://|g' -i usr/lib64/pkgconfig/*.pc
find usr/lib64/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs -r -I '{}' strip '{}'
find usr/bin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs -r -I '{}' strip '{}'

rm -fr /tmp/_out
mkdir /tmp/_out
cp -af usr/bin/openssl /tmp/_out/
cd /tmp/_out
file openssl
./openssl version -a
echo "====================="
echo "===== Providers ====="
echo "====================="
./openssl list -providers

echo "=========================="
echo "===== KEM Algorithms ====="
echo "=========================="
./openssl list -kem-algorithms

echo "================================"
echo "===== Signature Algorithms ====="
echo "================================"
./openssl list -signature-algorithms

echo "================================="
echo "===== Public Key Algorithms ====="
echo "================================="
./openssl list -public-key-algorithms

echo "====================="
echo "===== EC Curves ====="
echo "====================="
./openssl ecparam -list_curves

echo "======================"
echo "===== TLS Groups ====="
echo "======================"
./openssl list -all-tls-groups

_openssl_ver=$(./openssl version 2>&1 | grep -i '^openssl' | awk '{print $2}')
echo ${_openssl_ver} > version.txt
sleep 1
tar -zcf openssl-bin-${_openssl_ver}.tar.gz openssl
sleep 1
sha256sum -b openssl-bin-${_openssl_ver}.tar.gz > openssl-bin-${_openssl_ver}.tar.gz.sha256
./openssl s_client -status -msg -state -trace -connect www.google.com:443 -servername www.google.com </dev/null
rm -f openssl
cd /tmp
rm -fr "${_tmp_dir}"
rm -fr /tmp/openssl
echo
echo ' done'
echo
exit
