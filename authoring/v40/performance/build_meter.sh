#!/bin/sh
# Build with Debian native GNU binutils PE emulation. Import libraries contain only API names, no Windows code.
set -eu
src="$(dirname "$0")/process_meter.c"
dst="${1:?output EXE path}"
tmpdir="$(mktemp -d)"
printf 'void stub(void){}\n' > "$tmpdir/stub.c"
cc -m64 -nostdlib -c "$tmpdir/stub.c" -o "$tmpdir/stub.o"
objcopy -O pe-x86-64 "$tmpdir/stub.o" "$tmpdir/stub.obj"
make_imports() {
 dll="$1"
 shift
 { printf 'LIBRARY %s.dll\nEXPORTS\n' "$dll"; for name do printf '%s=stub\n' "$name"; done; } > "$tmpdir/$dll.def"
 ld -mi386pep --no-insert-timestamp --dll --entry stub --out-implib "$tmpdir/$dll.a" -o "$tmpdir/$dll.dll" "$tmpdir/stub.obj" "$tmpdir/$dll.def"
}
make_imports KERNEL32 GetCommandLineW OpenProcess CreateFileW WriteFile CloseHandle ExitProcess WaitForSingleObject K32GetProcessMemoryInfo GetProcessIoCounters GetProcessTimes GetTickCount64
make_imports SHELL32 CommandLineToArgvW
cc -m64 -mabi=ms -mno-red-zone -fno-pie -fno-pic -mcmodel=large -ffreestanding -fno-stack-protector -fno-asynchronous-unwind-tables -fno-unwind-tables -fno-ident -Os -c "$src" -o "$tmpdir/meter.o"
objcopy -O pe-x86-64 "$tmpdir/meter.o" "$tmpdir/meter.obj"
ld -mi386pep --image-base 0x400000 --no-insert-timestamp --subsystem windows --entry entry --strip-all "$tmpdir/meter.obj" "$tmpdir/KERNEL32.a" "$tmpdir/SHELL32.a" -o "$dst"
