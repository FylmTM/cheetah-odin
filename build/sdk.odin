// Cheetah's SDK: downloaded once from its releases on GitHub into cheetah-odin's own .out/sdk, and nowhere else.
package build

import "core:archive"
import _ "core:archive/zip"
import "core:crypto/hash"
import "core:encoding/hex"
import "core:fmt"
import "core:os"
import "core:strings"

Download :: struct {
	file:   string, // Of the release
	sha256: string,
}

// Those of SDK. A new version has new ones: `gh release view v<version> -R PurrNet/Cheetah --json assets`
when ODIN_OS == .Windows && ODIN_ARCH == .amd64 {
	DOWNLOAD :: Download{"purr-windows-x64.zip", "78069cc535b02c58bb1b41421c4ae2fe58fe1b63d4f2644ee9a3ad0dbed0c5ae"}
} else when ODIN_OS == .Linux && ODIN_ARCH == .amd64 {
	DOWNLOAD :: Download{"purr-linux-x64.zip", "af479620cde36838803d403468f9dd6257a0039678c0c8c6342eb4ac172e7932"}
} else when ODIN_OS == .Darwin && ODIN_ARCH == .arm64 {
	DOWNLOAD :: Download{"purr-macos-arm64.zip", "0055f373a7248c735fb5a658acba4120d7b73c1edc043616add2cf720b2ebd56"}
} else {
	DOWNLOAD :: Download{} // Cheetah has none for this machine
}

// Where it's downloaded to
@(private)
own_sdk :: proc(home: string) -> string {return join(home, OUT, "sdk", SDK)}

// CHEETAH_SDK, or <home>/.out/sdk/<version>, which is downloaded if it isn't there
@(private)
find_sdk :: proc(r: ^Rules) -> (folder: string, ok: bool) {
	if own := os.get_env("CHEETAH_SDK", context.allocator); own != "" do return absolute(own), true
	folder = own_sdk(r.home)
	if os.exists(join(folder, "VERSION")) do return folder, true
	if DOWNLOAD.file == "" {
		complain(
			r,
			"Cheetah has no SDK for %v on %v: it has them for Windows and Linux on x64, and macOS on Apple silicon",
			ODIN_OS,
			ODIN_ARCH,
		)
		return
	}
	return folder, download_sdk(r, folder)
}

// Several programs can do this at once. Each has files of its own, and the folder gets its name when it's whole
@(private = "file")
download_sdk :: proc(r: ^Rules, folder: string) -> bool {
	url := fmt.aprintf("https://github.com/PurrNet/Cheetah/releases/download/v%s/%s", SDK, DOWNLOAD.file)
	if r.say != nil do r.say(fmt.aprintf("Downloading Cheetah %s (about 100 MB) to %s", SDK, folder))
	new := fmt.aprintf("%s-%d-%d", folder, os.get_pid(), os.get_current_thread_id())
	file := fmt.aprintf("%s.zip", new)
	os.make_directory_all(new)
	defer {
		os.remove(file)
		os.remove_all(new)
	}

	// Windows 10, macOS and most Linuxes come with curl. On Windows it's named by its path, as Git has another one
	curl := "curl"
	when ODIN_OS == .Windows do curl = join(slashes(os.get_env("SystemRoot", context.allocator)), "System32/curl.exe")
	ran := run(r, {curl, "--fail", "--location", "--silent", "--show-error", "--retry", "3", "--output", file, url})
	if ran.code != 0 {
		complain(r, "%s can't be downloaded", url)
		note(r, "%s", strings.trim_space(ran.err))
		note(r, "You can unpack it yourself, and set CHEETAH_SDK to its folder")
		return false
	}
	data, unread := os.read_entire_file(file, context.allocator)
	if unread != nil {
		complain(r, "%s can't be read: %v", file, unread)
		return false
	}
	defer delete(data)
	digest := hash.hash_bytes(.SHA256, data, context.allocator)
	if got := string(hex.encode(digest, context.allocator) or_else nil); got != DOWNLOAD.sha256 {
		complain(r, "%s isn't the file that this version of cheetah-odin knows: its SHA-256 is %s", url, got)
		return false
	}

	if e := unpack(data, new); e != nil {
		complain(r, "%s can't be unpacked: %v", file, e)
		return false
	}
	// One that's there stays: another program was first, and may be using it already
	if e := os.rename(new, folder); e != nil && !os.exists(join(folder, "VERSION")) {
		complain(r, "%s can't be written: %v. If it's there and isn't a whole SDK, delete it", folder, e)
		return false
	}
	return true
}

@(private = "file")
unpack :: proc(data: []u8, to: string) -> archive.Error {
	a := archive.open(data) or_return
	defer archive.close(&a)
	archive.extract_all(&a, to) or_return
	when ODIN_OS != .Windows {
		// It leaves out who may run what
		entries := archive.iterator_create(&a)
		defer archive.iterator_destroy(&entries)
		for f in archive.iterate(&entries) {
			allowed := archive.to_os_permissions(f)
			if f.type == .Regular && .Execute_User in allowed do os.chmod(join(to, f.path), allowed) or_return
		}
	}
	return nil
}
