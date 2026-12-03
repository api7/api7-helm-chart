#!/usr/bin/env python3
"""Render and optional Kubernetes checks for gateway Service addressing."""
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
NODE_PORT_PATHS = {
    "apisix-gateway": ("gateway", "http", "nodePort"),
    "apisix-gateway-tls": ("gateway", "tls", "nodePort"),
    "apisix-gateway-9082": (
        "gateway", "http", "additionalContainerPorts", 0, "nodePort"),
    "apisix-gateway-tls-9445": (
        "gateway", "tls", "additionalContainerPorts", 0, "nodePort"),
    "apisix-gateway-pp": (
        "apisix", "proxyProtocol", "listenHttpNodePort"),
    "apisix-gateway-pp-tls": (
        "apisix", "proxyProtocol", "listenHttpsNodePort"),
    "prometheus": ("serviceMonitor", "nodePort"),
    "proxy-tcp-0": ("gateway", "stream", "tcp", 0, "nodePort"),
    "proxy-udp-0": ("gateway", "stream", "udp", 0, "nodePort"),
}


def set_node_port(values, name, value):
    path = NODE_PORT_PATHS[name]
    parent = values
    for key in path[:-1]:
        parent = parent[key]
    parent[path[-1]] = value


def fixture(kind, ip=None, fixed=False, auto=False):
    values = {"etcd": {"enabled": False}, "gateway": {
        "type": kind, "clusterIP": ip,
        "http": {"enabled": True,
                 "additionalContainerPorts": [{"port": 9082}]},
        "tls": {"enabled": True, "additionalContainerPorts": [{"port": 9445}]},
        "stream": {"enabled": True, "autoAssignNodePort": auto,
                   "tcp": [{"addr": 31000}], "udp": [{"addr": 31001}]},
    }, "apisix": {"proxyProtocol": {
        "listenHttpPort": 9081, "listenHttpsPort": 9444,
    }}, "serviceMonitor": {"enabled": True}}
    for name, port in FIXED.items():
        set_node_port(values, name, port if fixed else None)
    return values


class GatewayServiceTest(unittest.TestCase):
    def render(self, values=None, error=None):
        command = [os.environ.get("HELM_BIN", "helm"), "template",
                   "service-test", str(CHART), "--show-only",
                   "templates/service-gateway.yaml"]
        with tempfile.TemporaryDirectory() as directory:
            if values is not None:
                path = Path(directory) / "values.yaml"
                path.write_text(yaml.safe_dump(values), encoding="utf-8")
                command.extend(["-f", str(path)])
            result = subprocess.run(command, capture_output=True, text=True)
        if error:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(error, result.stderr)
            return
        self.assertEqual(result.returncode, 0, result.stderr)
        return yaml.safe_load(result.stdout)

    def assert_node_ports(self, spec, expected):
        actual = {p["name"]: p["nodePort"] for p in spec["ports"]
                  if "nodePort" in p}
        self.assertEqual(actual, expected)
        for value in actual.values():
            self.assertIs(type(value), int)

    def test_chart_defaults(self):
        spec = self.render()["spec"]
        self.assertEqual(spec["type"], "NodePort")
        self.assertNotIn("clusterIP", spec)
        self.assertEqual(
            {p["name"]: p["port"] for p in spec["ports"]},
            {"apisix-gateway": 80, "apisix-gateway-tls": 443},
        )
        self.assert_node_ports(spec, {})

    def test_cluster_ip(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for ip, expected in ((None, None), ("", None), (" \t ", None),
                                 ("10.96.0.50", "10.96.0.50"),
                                 (" 10.96.0.50 ", "10.96.0.50"),
                                 ("fd00::50", "fd00::50")):
                with self.subTest(kind=kind, ip=ip):
                    spec = self.render(fixture(kind, ip))["spec"]
                    self.assertEqual(spec["type"], kind)
                    self.assertEqual("clusterIP" in spec, expected is not None)
                    self.assertEqual(spec.get("clusterIP"), expected)
            values = fixture(kind)
            del values["gateway"]["clusterIP"]
            self.assertNotIn("clusterIP", self.render(values)["spec"])

    def test_invalid_cluster_ip_type(self):
        for ip in (123, False):
            with self.subTest(ip=ip):
                self.render(fixture("ClusterIP", ip),
                            error="gateway.clusterIP must be a string")

    def test_external_name_cluster_ip(self):
        for ip in (None, "", " \t "):
            with self.subTest(ip=ip):
                spec = self.render(fixture("ExternalName", ip))["spec"]
                self.assertNotIn("clusterIP", spec)
                self.assertNotIn("externalTrafficPolicy", spec)
        self.render(fixture("ExternalName", "10.96.0.50"),
                    error="gateway.clusterIP cannot be set for ExternalName")

    def test_headless_service(self):
        for ip in ("None", " none ", " NONE "):
            with self.subTest(ip=ip):
                spec = self.render(fixture("ClusterIP", ip))["spec"]
                self.assertEqual(spec["clusterIP"], "None")
            for kind in ("NodePort", "LoadBalancer", "ExternalName"):
                with self.subTest(kind=kind, ip=ip):
                    self.render(fixture(kind, ip),
                                error="gateway.clusterIP cannot be")

    def test_node_ports(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for fixed in (False, True):
                with self.subTest(kind=kind, fixed=fixed):
                    spec = self.render(fixture(kind, fixed=fixed))["spec"]
                    expected = FIXED if fixed and kind != "ClusterIP" else {}
                    self.assert_node_ports(spec, expected)
                    if kind == "ClusterIP":
                        self.assertNotIn("externalTrafficPolicy", spec)
                    else:
                        self.assertEqual(spec["externalTrafficPolicy"],
                                         "Cluster")

    def test_string_node_ports(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for padded in (False, True):
                with self.subTest(kind=kind, padded=padded):
                    values = fixture(kind)
                    for name, port in FIXED.items():
                        value = f" 0{port} " if padded else str(port)
                        set_node_port(values, name, value)
                    spec = self.render(values)["spec"]
                    self.assert_node_ports(
                        spec, {} if kind == "ClusterIP" else FIXED,
                    )

    def test_empty_node_ports(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for value in (None, "", " \t ", 0, "0", " 000 "):
                with self.subTest(kind=kind, value=value):
                    values = fixture(kind)
                    for name in NODE_PORT_PATHS:
                        set_node_port(values, name, value)
                    self.assert_node_ports(self.render(values)["spec"], {})

    def test_invalid_node_ports(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            for name, path in NODE_PORT_PATHS.items():
                with self.subTest(kind=kind, name=name):
                    values = fixture(kind)
                    set_node_port(values, name, "invalid")
                    field = ".".join(str(key) for key in path)
                    self.render(values, error=field + " must contain")

    def test_stream_auto_assignment(self):
        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            with self.subTest(kind=kind):
                values = fixture(kind, fixed=True, auto=True)
                for name in ("proxy-tcp-0", "proxy-udp-0"):
                    set_node_port(values, name, "ignored")
                spec = self.render(values)["spec"]
                expected = {} if kind == "ClusterIP" else dict(
                    FIXED, **{"proxy-tcp-0": 31000, "proxy-udp-0": 31001},
                )
                self.assert_node_ports(spec, expected)

    def test_stream_ranges(self):
        for auto in (False, True):
            with self.subTest(auto=auto):
                values = fixture("NodePort", auto=auto)
                values["gateway"]["stream"].update({
                    "tcp": ["31000-31001", {"addr": "127.0.0.1:31002-31003"}],
                    "udp": [{"addr": "31004-31005"}],
                })
                spec = self.render(values)["spec"]
                self.assertEqual(
                    {p["name"]: p["port"] for p in spec["ports"]
                     if p["name"].startswith("proxy-")},
                    {"proxy-tcp-0": 31000, "proxy-tcp-1": 31001,
                     "proxy-tcp-2": 31002, "proxy-tcp-3": 31003,
                     "proxy-udp-0": 31004, "proxy-udp-1": 31005},
                )
                expected = {} if not auto else {
                    "proxy-tcp-0": 31000, "proxy-tcp-1": 31001,
                    "proxy-tcp-2": 31002, "proxy-tcp-3": 31003,
                    "proxy-udp-0": 31004, "proxy-udp-1": 31005,
                }
                self.assert_node_ports(spec, expected)

    @unittest.skipUnless(os.environ.get("KUBE_SERVICE_TEST") == "1",
                         "set KUBE_SERVICE_TEST=1 for live Kubernetes checks")
    def test_kubernetes_service(self):
        def kubectl(*args, manifest=None):
            result = subprocess.run(
                ["kubectl", "--namespace", "default", *args],
                capture_output=True, text=True,
                input=yaml.safe_dump(manifest) if manifest else None,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            return result.stdout

        for kind in ("ClusterIP", "NodePort", "LoadBalancer"):
            with self.subTest(kind=kind):
                manifest = self.render(fixture(kind, "10.96.0.250",
                                               fixed=True))
                name = f"gateway-addressing-{os.getpid()}"
                manifest["metadata"]["name"] = name
                try:
                    kubectl("create", "--save-config", "-f", "-",
                            manifest=manifest)
                    created = yaml.safe_load(kubectl(
                        "get", "service", name, "-o", "yaml"))
                    self.assertEqual(created["spec"]["type"], kind)
                    self.assertEqual(created["spec"]["clusterIP"],
                                     "10.96.0.250")
                    self.assert_node_ports(
                        created["spec"], {} if kind == "ClusterIP" else FIXED,
                    )
                    manifest["metadata"]["annotations"] = {
                        "gateway-service-test": "updated",
                    }
                    kubectl("apply", "-f", "-", manifest=manifest)
                    updated = yaml.safe_load(kubectl(
                        "get", "service", name, "-o", "yaml"))
                    self.assertEqual(updated["spec"]["clusterIP"],
                                     "10.96.0.250")
                    self.assertEqual(updated["spec"]["ports"],
                                     created["spec"]["ports"])
                    self.assertEqual(updated["metadata"]["annotations"][
                        "gateway-service-test"], "updated")
                finally:
                    kubectl("delete", "-f", "-", "--ignore-not-found",
                            "--wait=true", manifest=manifest)


if __name__ == "__main__":
    unittest.main(verbosity=2)
