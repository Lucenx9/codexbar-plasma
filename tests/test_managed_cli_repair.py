"""Exercise reinstalling over a damaged managed CLI copy."""
import os
import shutil
import unittest

from managed_cli_test_support import ManagedCliFixture, cli


class ManagedCliRepairTests(ManagedCliFixture, unittest.TestCase):
    def damage_updated_installation(self):
        self.operation("install")
        previous = self.root / os.readlink(self.root / "current")
        self.publish("0.63.0")
        self.operation("update")
        (self.root / "current/receipt.json").unlink()
        os.utime(previous, (0, 0))
        return previous

    def test_repair_preserves_rollback_past_the_cleanup_grace_period(self):
        self.damage_updated_installation()
        repaired = self.operation("install")
        self.assertEqual(repaired["version"], "0.63.0")
        self.assertEqual(repaired["previous"], "0.62.0")
        restored = self.operation("rollback", expected_previous="0.62.0")
        self.assertEqual((restored["status"], restored["version"]), ("restored", "0.62.0"))

    def test_repair_rejects_an_incomplete_previous_release(self):
        previous = self.damage_updated_installation()
        (previous / "receipt.json").unlink()
        self.assertEqual(self.operation("install")["previous"], "")
        self.assertEqual(cli.state_record(self.root)["previous"], "")

    def test_repair_cannot_offer_the_installed_version_for_rollback(self):
        self.damage_updated_installation()
        self.publish("0.62.0")
        repaired = self.operation("install")
        self.assertEqual(repaired["version"], "0.62.0")
        self.assertEqual(repaired["previous"], "")

    def test_install_replaces_damaged_active_copy(self):
        for damage in ("deleted release", "missing receipt"):
            for latest in ("0.62.0", "0.63.0"):
                with self.subTest(damage=damage, latest=latest):
                    shutil.rmtree(self.root, ignore_errors=True)
                    self.publish("0.62.0")
                    self.operation("install")
                    damaged = os.readlink(self.root / "current")
                    if damage == "deleted release":
                        shutil.rmtree(self.root / damaged)
                    else:
                        (self.root / damaged / "receipt.json").unlink()
                    self.assertEqual(cli.status(self.root)["status"], "absent")
                    self.publish(latest)
                    result = self.operation("install")
                    self.assertEqual((result["status"], result["version"]), ("installed", latest))
                    self.assertEqual(cli.status(self.root)["status"], "ready")

    def test_install_refuses_forged_active_pointer(self):
        cli.private_directory(self.root)
        (self.root / "current").symlink_to("/usr/bin")
        with self.assertRaisesRegex(ValueError, "activation_origin"):
            self.operation("install")
        self.assertEqual(os.readlink(self.root / "current"), "/usr/bin")


if __name__ == "__main__":
    unittest.main()
