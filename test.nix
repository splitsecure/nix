{ pkgs, module }:

# A VM with the module enabled and no network: s2 never reaches a server.
pkgs.testers.runNixOSTest {
  name = "splitsecure";

  nodes.machine = {
    imports = [ module ];
    services.splitsecure.enable = true;
    users.users.alice = {
      isNormalUser = true;
      uid = 1000;
    };
  };

  testScript =
    { nodes, ... }:
    let
      inherit (nodes.machine.services.splitsecure.package) version;
    in
    ''
      import re

      def as_alice(cmd):
          return machine.succeed(f"su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 {cmd}'")

      def daemon_pid(status):
          m = re.search(r"pid +(\d+)", status)
          assert m, f"no pid in {status!r}"
          return m.group(1)

      machine.wait_for_unit("multi-user.target")

      with subtest("s2 is on PATH"):
          first = machine.succeed("s2 version").splitlines()[0]
          assert first == "s2 v${version}", f"s2 version printed {first!r}"

      with subtest("systemd runs the machine daemon"):
          machine.wait_for_unit("splitsecure-machine.service")
          status = machine.succeed("s2 --machine daemon status")
          print(status)
          unit_pid = machine.succeed("systemctl show -p MainPID --value splitsecure-machine.service").strip()
          assert daemon_pid(status) == unit_pid, f"the machine daemon is not the unit's process {unit_pid}"

      def user_unit(prop):
          return as_alice(f"systemctl --user show -p {prop} --value splitsecure.service").strip()

      with subtest("the user unit exits at login for a user who never ran s2"):
          machine.succeed("loginctl enable-linger alice")
          machine.wait_for_unit("user@1000.service")
          machine.wait_until_succeeds("su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show -p ExecMainPID --value splitsecure.service' | grep -qvx 0")
          machine.wait_until_succeeds("su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show -p ActiveState --value splitsecure.service' | grep -qx inactive")
          assert user_unit("Result") == "success", "the user unit failed"

      with subtest("the first s2 command starts the user's daemon through systemd"):
          started = as_alice("s2 daemon start")
          print(started)
          as_alice("systemctl --user is-active splitsecure.service")
          unit_pid = user_unit("MainPID")
          assert daemon_pid(started) == unit_pid, f"the daemon is not the unit's process {unit_pid}"
          status = as_alice("s2 daemon status")
          print(status)
          assert "by the systemd user unit for all users" in status, "s2 does not see the user unit"

      with subtest("the user unit starts the daemon at the next login"):
          machine.succeed("systemctl stop user@1000.service")
          machine.succeed("systemctl start user@1000.service")
          machine.wait_for_unit("user@1000.service")
          machine.wait_until_succeeds("su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active splitsecure.service'")
          unit_pid = user_unit("MainPID")
          machine.wait_until_succeeds("su - alice -c 'XDG_RUNTIME_DIR=/run/user/1000 s2 daemon status'")
          assert daemon_pid(as_alice("s2 daemon status")) == unit_pid
    '';
}
