"""Regression tests for the Surface posttransaction check. No host DKMS or notifications."""
from pathlib import Path
import os, subprocess, tempfile, unittest

SCRIPT = Path(__file__).resolve().parents[1] / "platform/policy/n1x-dkms-check"
OLD, NEW = "7.3.8-8-omarchy", "7.3.8-11-omarchy"
PACKAGES = ("surface-n1x-ssam", "surface-n1x-pprof", "n1x-surface-audio",
            "n1x-carveout-memmap", "n1x-power-button", "n1x-spi-hid", "surface-ultra-camera")

class UpdateCheck(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.mods = self.root / "usr/lib/modules"
        self.guard = self.root / "var/lib/n1x-dkms-guard"
        self.guard.mkdir(parents=True)
        self.check = self.root / "check"
        source = SCRIPT.read_text()
        for prefix in ("/usr/lib/modules/", "/usr/src/", "/var/lib/n1x-dkms-guard/", "/run/user/"):
            source = source.replace(prefix, str(self.root)+prefix)
        self.check.write_text(source)
        self.command("notify-send", "exit 0")
        self.command("uname", f"echo {OLD}")
        self.command("pacman", """case "${!#}" in
            */modules.builtin) if [[ -e "${!#}.owned" ]]; then echo linux-omarchy; else exit 1; fi ;;
            *) exit 1 ;;
        esac""")
        self.command("dkms", """while (( $# )); do
            case $1 in -m) p=$2; shift;; -k) k=$2; shift;; esac
            shift
        done
        [[ -n $k ]] || exit 1
        for rec in "$ROOT/usr/lib/modules/$k"/records/*; do
            [[ -f $rec && ( -z $p || $p == "${rec##*/}" ) ]] || continue
            echo "${rec##*/}/1.0, $k, aarch64: $(cat "$rec")"
        done""")
        for pkg in PACKAGES:
            d = self.root / f"usr/src/{pkg}-1.0"
            d.mkdir(parents=True)
            (d/"dkms.conf").touch()
        self.kernel(NEW)
        (self.root/"usr/src/linux-omarchy").symlink_to(self.mods/NEW/"build")

    def command(self, name, body):
        f = self.root/name
        f.write_text("#!/bin/bash\n"+body+"\n")
        f.chmod(0o700)

    def kernel(self, name, owned=True):
        d = self.mods/name
        (d/"build/include/config").mkdir(parents=True)
        (d/"build/include/config/kernel.release").write_text(name+"\n")
        (d/"modules.builtin").touch()
        if owned: (d/"modules.builtin.owned").touch()
        (d/"records").mkdir()
        if owned:
            for p in PACKAGES: (d/"records"/p).write_text("installed")
            (d/"records/n1x-surface-audio").write_text("installed (Original modules exist)")

    def verify(self, code, *messages):
        result = subprocess.run(["bash", self.check], text=True, capture_output=True,
                 env={"ROOT":str(self.root),"PATH":str(self.root)+":/usr/bin"})
        self.assertEqual(result.returncode,code,result.stderr)
        for msg in messages: self.assertIn(msg,result.stderr)
        return result.stderr

    def test_healthy_target(self):
        self.verify(0)

    def test_retained_running_tree_is_not_an_install_target(self):
        self.kernel(OLD, owned=False)
        self.verify(0)

    def test_installed_second_kernel_still_checked(self):
        self.kernel(OLD)
        (self.mods/OLD/"records/surface-n1x-ssam").unlink()
        self.verify(1, "surface-n1x-ssam", OLD)

    def test_each_build_only_status_fails_for_target(self):
        for p in PACKAGES:
            with self.subTest(package=p):
                rec = self.mods/NEW/"records"/p
                rec.write_text("built")
                self.verify(1, p, NEW)
                rec.write_text("installed")

    def test_retained_tree_cannot_mask_new_failure(self):
        self.kernel(OLD, owned=False)
        (self.mods/NEW/"records/n1x-surface-audio").unlink()
        self.assertNotIn(OLD, self.verify(1, "n1x-surface-audio", NEW))

    def test_unowned_only_tree_is_checked(self):
        (self.mods/NEW/"modules.builtin.owned").unlink()
        (self.mods/NEW/"records/surface-n1x-pprof").unlink()
        self.verify(1, NEW, "surface-n1x-pprof")

    def test_missing_target_headers(self):
        (self.mods/NEW/"build").rename(self.root/"lost-headers")
        self.verify(1, NEW, "headers")

    def test_no_build_targets(self):
        (self.mods/NEW).rename(self.root/"missing-kernel")
        self.verify(1, "No Omarchy kernel")

    def test_missing_kernel_payload(self):
        (self.mods/NEW/"modules.builtin").unlink()
        self.verify(1, "Missing kernel files", NEW)

    def test_query_failure(self):
        self.command("dkms", "exit 2")
        self.verify(1, "Cannot query DKMS", NEW)

    def test_module_difference_is_not_a_clean_install(self):
        (self.mods/NEW/"records/n1x-surface-audio").write_text(
            "installed (Original modules exist) (Differences between built and installed modules)")
        self.verify(1, "n1x-surface-audio", NEW)

    def test_rebase_marker(self):
        (self.guard/"audio.NEEDS-REBASE").write_text("rebase pending")
        self.verify(1, "rebase pending")

if __name__=="__main__": unittest.main()
