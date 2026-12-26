#!/usr/bin/env bash
# mkxbpskey.sh: buat file key xbps (.plist) dari public key OpenSSH (*.pem.pub).
# Pakai: ./mkxbpskey.sh [-k <key.pem.pub>] [-p <folder-output>]
# Tanpa flag: skrip bertanya lokasi file *.pem.pub dan folder output.
set -eu

dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
key=""
out=""
by=${SIGNED_BY:-T4n Labs}

# Default file key: di folder skrip, atau di key-repo/t4nlabs
defkey="$dir/keys"
[ -f "$defkey" ] || defkey="$dir/key-repo/t4nlabs/key.pem.pub"

usage() {
	cat <<EOF
Pakai: $0 [-k <public-key.pem.pub>] [-p <folder-output>]
  -k, --key <file>   file public key OpenSSH (*.pem.pub)
  -p, --path <dir>   folder output file .plist
Tanpa flag, skrip akan bertanya lokasi key dan folder output.
EOF
}


while [ $# -gt 0 ]; do
	case "$1" in
		-k|--key)
			[ $# -ge 2 ] || { echo "opsi $1 butuh argumen" >&2; exit 1; }
			key=$2; shift 2 ;;
		--key=*) key=${1#*=}; shift ;;
		-p|--path)
			[ $# -ge 2 ] || { echo "opsi $1 butuh argumen" >&2; exit 1; }
			out=$2; shift 2 ;;
		--path=*) out=${1#*=}; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "opsi tidak dikenal: $1" >&2; usage >&2; exit 1 ;;
	esac
done

command -v ssh-keygen >/dev/null || { echo "ssh-keygen tidak ditemukan" >&2; exit 1; }

# Tanya file key jika tidak diberi -k
if [ -z "$key" ]; then
	read -e -r -p "File *.pem.pub di mana? [default: $defkey]: " key || true
	[ -n "${key:-}" ] || key="$defkey"
fi
[ -f "$key" ] || { echo "kunci publik tidak ditemukan: $key" >&2; exit 1; }

# Tanya folder output jika tidak diberi -p
if [ -z "$out" ]; then
	read -e -r -p 'Mau diletakkan di folder mana? [default: keys]: ' out || true
	[ -n "${out:-}" ] || out=keys
fi

# 1) fingerprint MD5 -> nama file. Buang awalan "MD5:"
fp=$(ssh-keygen -E md5 -lf "$key" | awk '{print $2}' | sed 's/^MD5://')

# 2) ukuran key (4096)
bits=$(ssh-keygen -lf "$key" | awk '{print $1}')

# 3) public key OpenSSH -> PEM (BEGIN PUBLIC KEY)
pem=$(ssh-keygen -e -m PKCS8 -f "$key")

# 4) PEM -> base64, diindent supaya rapi di dalam <data>
tab=$(printf '\t')
data=$(printf '%s\n' "$pem" | base64 | sed "s/^/$tab/")

mkdir -p "$out"
cat > "$out/$fp.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>public-key</key>
	<data>
$data
	</data>
	<key>public-key-size</key>
	<integer>$bits</integer>
	<key>signature-by</key>
	<string>$by</string>
</dict>
</plist>
PLIST

echo "dibuat: $out/$fp.plist"
