#!/usr/bin/env python3
"""Render checks for the gateway Service's clusterIP and nodePorts."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import yaml

CHART = Path(__file__).resolve().parents[2] / "charts/gateway"
FIXED = {
    "apisix-gateway": 30080, "apisix-gateway-tls": 30443,
    "apisix-gateway-9082": 30082, "apisix-gateway-tls-9445": 30445,
    "apisix-gateway-pp": 30081, "apisix-gateway-pp-tls": 30444,
    "prometheus": 30091, "proxy-tcp-0": 32000, "proxy-udp-0": 32001,
}


class GatewayServiceTest(unittest.TestCase):
    def render(self, kind, ip=None, fixed=False, auto=False, error=None):
        tcp, udp = {"addr": 31000}, {"addr": 31001}
        if fixed:
            tcp["nodePort"], udp["nodePort"] = 32000, 32001
        values = {"etcd": {"enabled": False}, "gateway": {
            "type": kind, "clusterIP": ip,
            "http": {"nodePort": 30080 if fixed else None,
                     "additionalContainerPorts": [{
                         "port": 9082, "nodePort": 30082 if fixed else None,
                     }]},
            "tls": {"nodePort": 30443 if fixed else None,
                    "additionalContainerPorts": [
                        {"port": 9445, "nodePort": 30445 if fixed else None}]},
            "stream": {"enabled": True, "autoAssignNodePort": auto,
                       "tcp": [tcp], "udp": [udp]},
        }, "apisix": {"proxyProtocol": {
            "listenHttpPort": 9081, "listenHttpsPort": 9444,
            "listenHttpNodePort": 30081 if fixed else None,
            "listenHttpsNodePort": 30444 if fixed else None,
        }}, "serviceMonitor": {
            "enabled": True, "nodePort": 30091 if fixed else None,
        }}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "values.yaml"
            path.write_text(yaml.safe_dump(values))
            result = subprocess.run(
                [os.environ.get("HELM_BIN", "helm"), "template",
                 "service-test", str(CHART), "-f", str(path), "--show-only",
                 "templates/service-gateway.yaml"],
                capture_output=True, text=True,
            )
        if error:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stderr)
            return
        self.assertEqual(result.returncode, 0, result.stderr)
        return yaml.safe_load(result.stdout)["spec"]

    def test_cluster_ip(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for ip in (None, "", "10.96.0.50", "fd00::50"):
                with self.subTest(kind=kind, ip=ip):
                    spec = self.render(kind, ip)
                    self.assertEqual(spec["type"], kind)
                    self.assertEqual("clusterIP" in spec, bool(ip))
                    self.assertEqual(spec.get("clusterIP"), ip or None)

    def test_node_ports(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for fixed in (False, True):
                with self.subTest(kind=kind, fixed=fixed):
                    spec = self.render(kind, fixed=fixed)
                    actual = {p["name"]: p["nodePort"] for p in spec["ports"]
                              if "nodePort" in p}
                    expected = FIXED if fixed and kind != "ClusterIP" else {}
                    self.assertEqual(actual, expected)

    def test_stream_auto_assignment(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            with self.subTest(kind=kind):
                spec = self.render(kind, auto=True)
                actual = {p["name"]: p["nodePort"] for p in spec["ports"]
                          if "nodePort" in p}
                expected = {} if kind == "ClusterIP" else {
                    "proxy-tcp-0": 31000, "proxy-udp-0": 31001,
                }
                self.assertEqual(actual, expected)

    def test_headless_service(self):
        self.assertEqual(
            self.render("ClusterIP", "None").get("clusterIP"), "None",
        )
        for kind in ("NodePort", "LoadBalancer"):
            with self.subTest(kind=kind):
                self.render(
                    kind, "None", error="gateway.clusterIP cannot be None",
                )


if __name__ == "__main__":
    unittest.main(verbosity=2)
