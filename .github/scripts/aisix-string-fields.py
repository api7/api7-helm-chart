#!/usr/bin/env python3
"""String fields of charts/aisix fed from values stay strings.

A Secret named 123 or a key named true is valid, but unquoted in the manifest
it is another type, which the API server refuses. Needs helm and PyYAML.
"""

import json
import os
import re
import subprocess
import unittest

import yaml

# Helm and the API server read 1e3 as a number; PyYAML alone does not.
yaml.SafeLoader.add_implicit_resolver(
    "tag:yaml.org,2002:float",
    re.compile(r"^[-+]?[0-9]+(\.[0-9]*)?[eE][-+]?[0-9]+$"),
    list("-+0123456789"),
)

CHART = os.environ.get("CHART_DIR", "charts/aisix")
STRING_KEYS = {
    "name",
    "key",
    "namespace",
    "secretName",
    "serviceAccountName",
    "priorityClassName",
}
STRING_MAPS = {
    "labels",
    "annotations",
    "matchLabels",
    "nodeSelector",
    "stringData",
}


def render(values, release="ci", namespace="default"):
    result = subprocess.run(
        ["helm", "template", release, CHART, "-n", namespace, "-f", "-"],
        input=json.dumps(values),
        text=True,
        capture_output=True,
    )
    if result.returncode:
        raise AssertionError(result.stderr)
    return [d for d in yaml.safe_load_all(result.stdout) if d]


def non_strings(node, path=""):
    if isinstance(node, list):
        return [
            p
            for i, v in enumerate(node)
            for p in non_strings(v, f"{path}[{i}]")
        ]
    if not isinstance(node, dict):
        return []
    found = []
    for key, value in node.items():
        here = f"{path}.{key}"
        if key in STRING_MAPS or (
            key == "metadata" and path.startswith(".spec.triggers")
        ):
            found += [
                f"{here}.{k}"
                for k, v in value.items()
                if not (isinstance(k, str) and isinstance(v, str))
            ]
        elif key == "matchNames":
            found += [here for v in value if not isinstance(v, str)]
        elif key in STRING_KEYS or (key == "value" and "name" in node):
            found += [] if isinstance(value, str) else [here]
        else:
            found += non_strings(value, here)
    return found


def common(name, key):
    ref = {"name": name, "key": key}
    return {
        "global": {"imagePullSecrets": [{"name": name}]},
        "rateLimit": {
            "backend": "redis",
            "redis": {"existingSecret": name, "existingSecretKey": key},
        },
        "configSecrets": {
            "cache.redis.password": {"secretName": name, "key": key}
        },
        "serviceAccount": {"name": name, "annotations": {"id": key}},
        "extraEnvVars": [
            {"name": "PLAIN", "value": key},
            {"name": "SECRET", "valueFrom": {"secretKeyRef": ref}},
            {"name": "CONFIG", "valueFrom": {"configMapKeyRef": ref}},
        ],
        "extraEnvVarsSecret": name,
        "extraEnvVarsCM": name,
        "annotations": {"id": key},
        "podAnnotations": {"id": key},
        "podLabels": {"id": key},
        "nodeSelector": {"id": key},
        "priorityClassName": name,
        "service": {"annotations": {"id": key}},
        "metrics": {
            "service": {"annotations": {"id": key}},
            "serviceMonitor": {
                "enabled": True,
                "namespace": name,
                "labels": {"id": key},
            },
        },
        "listeners": [{
            "name": "https",
            "containerPort": 3443,
            "servicePort": 443,
            "tls": {"secretName": name},
        }],
        "keda": {
            "enabled": True,
            "annotations": {"id": key},
            "triggers": [{
                "type": "prometheus",
                "name": False,
                "metadata": {"threshold": key},
                "authenticationRef": {"name": name},
            }],
        },
    }


def connected(**certificate):
    return {
        "controlPlane": {
            "enabled": True,
            "baseURL": "https://cp.example.com:7944",
            "certificate": certificate,
        }
    }


# A number is a float to Helm when it comes from a values file.
CASES = (
    [(20261225, "20261225", True, "true")]
    + [(t, t, t, t) for t in ("123", "true", "1e3", "null")]
)


class StringFieldsTest(unittest.TestCase):
    def check(self, values, name, key, secrets):
        documents = render(values)
        for doc in documents:
            self.assertEqual(non_strings(doc), [], doc["kind"])
        pod = next(d for d in documents if d["kind"] == "Deployment")["spec"][
            "template"
        ]["spec"]
        self.assertEqual(pod["imagePullSecrets"], [{"name": name}])
        self.assertEqual(
            (pod["serviceAccountName"], pod["priorityClassName"]), (name, name)
        )
        self.assertEqual(pod["nodeSelector"], {"id": key})
        container = pod["containers"][0]
        self.assertEqual(
            [next(iter(e.values()))["name"] for e in container["envFrom"]],
            [name] * 2,
        )
        refs = [
            next(iter(e["valueFrom"].values()))
            for e in container["env"]
            if "valueFrom" in e
        ]
        self.assertGreaterEqual(len(refs), 4)
        self.assertTrue(all(r["name"] == name for r in refs), refs)
        volumes = {v["name"]: v for v in pod["volumes"]}
        self.assertEqual(
            {n: volumes[n]["secret"]["secretName"] for n in secrets},
            dict.fromkeys(secrets, name),
        )
        return volumes, refs

    def test_control_plane_mode(self):
        for name, want_name, key, want_key in CASES:
            with self.subTest(name=name, key=key):
                values = {
                    **common(name, key),
                    **connected(existingSecret=name, certKey=key),
                }
                volumes, refs = self.check(
                    values, want_name, want_key, ["cp-mtls", "tls-https"]
                )
                self.assertEqual(
                    volumes["cp-mtls"]["secret"]["items"][0],
                    {"key": want_key, "path": "cert.pem"},
                )
                self.assertEqual({r["key"] for r in refs}, {want_key})
                # The wiring that reads the bundle from environment variables.
                values["extraEnvVars"].append(
                    {"name": "AISIX_MANAGED__CP_CA_PEM", "value": "pem"}
                )
                _, refs = self.check(
                    values, want_name, want_key, ["tls-https"]
                )
                self.assertEqual(sum(r["key"] == want_key for r in refs), 5)

    def test_standalone_mode(self):
        for name, want_name, key, want_key in CASES:
            with self.subTest(name=name, key=key):
                values = {
                    **common(name, key),
                    "controlPlane": {"enabled": False},
                    "standalone": {"existingSecret": name},
                    "admin": {
                        "enabled": True,
                        "existingSecret": name,
                        "existingSecretKey": key,
                        "tls": {"secretName": name},
                        "service": {"annotations": {"id": key}},
                    },
                }
                _, refs = self.check(
                    values,
                    want_name,
                    want_key,
                    ["resources", "admin-tls", "tls-https"],
                )
                self.assertEqual({r["key"] for r in refs}, {want_key})
                values["standalone"] = {"existingConfigMap": name}
                volumes, _ = self.check(
                    values, want_name, want_key, ["admin-tls", "tls-https"]
                )
                self.assertEqual(
                    volumes["resources"]["configMap"], {"name": want_name}
                )

    def test_values_without_a_faithful_text_are_refused(self):
        """1.10 is 1.1 once parsed, and unescaped dots in --set nest a map."""
        valid = connected(existingSecret="bundle")
        for value in (
            1.10,
            1234567890123456789,
            -1234567890123456789,
            {"a": "b"},
            ["a"],
        ):
            for setting in (
                {"extraEnvVars": [{"name": "X", "value": value}]},
                {"serviceAccount": {"annotations": {"id": value}}},
            ):
                with self.subTest(setting=setting), self.assertRaisesRegex(
                    AssertionError, "expected a string but got"
                ):
                    render({**valid, **setting})

    def test_null_still_removes_a_map_key(self):
        """An empty string would ask for a node whose label is empty."""
        documents = render({
            **connected(existingSecret="bundle"),
            "nodeSelector": {"zone": "a", "disktype": None},
        })
        pod = next(d for d in documents if d["kind"] == "Deployment")["spec"][
            "template"
        ]["spec"]
        self.assertEqual(pod["nodeSelector"], {"zone": "a", "disktype": None})

    def test_numeric_admin_keys(self):
        def standalone(keys):
            return render({
                "controlPlane": {"enabled": False},
                "standalone": {"existingSecret": "r"},
                "admin": {"enabled": True, "keys": keys},
            })

        secret = next(
            d
            for d in standalone([20261225, "k2"])
            if d["metadata"]["name"] == "ci-aisix-admin"
            and d["kind"] == "Secret"
        )
        self.assertEqual(secret["stringData"], {"admin-keys": "20261225,k2"})
        with self.assertRaisesRegex(
            AssertionError, "expected a string but got"
        ):
            standalone([1.10])

    def test_listener_named_like_a_boolean(self):
        documents = render({
            **connected(existingSecret="bundle"),
            "listeners": [
                {"name": "true", "containerPort": 3443, "servicePort": 443}
            ],
        })
        pod = next(d for d in documents if d["kind"] == "Deployment")["spec"][
            "template"
        ]["spec"]
        self.assertEqual(pod["containers"][0]["ports"][0]["name"], "true")
        self.assertEqual(
            pod["containers"][0]["readinessProbe"]["httpGet"]["port"], "true"
        )
        port = next(
            d
            for d in documents
            if d["metadata"]["name"] == "ci-aisix" and d["kind"] == "Service"
        )["spec"]["ports"][0]
        self.assertEqual((port["name"], port["targetPort"]), ("true", "true"))

    def test_chart_rendered_bundle_and_release_names(self):
        values = {
            **connected(
                cert="c",
                key="k",
                ca="a",
                certKey="1",
                keyKey="true",
                caKey="null",
            ),
            "nameOverride": "456",
            "fullnameOverride": "789",
            "podDisruptionBudget": {"enabled": True},
            "autoscaling": {"enabled": True},
            "resources": {"requests": {"cpu": "1"}},
            "metrics": {"serviceMonitor": {"enabled": True}},
        }
        documents = render(values, release="123", namespace="321")
        for doc in documents:
            self.assertEqual(non_strings(doc), [], doc["kind"])
        bundle = next(d for d in documents if d["kind"] == "Secret")
        self.assertEqual(
            bundle["stringData"], {"1": "c", "true": "k", "null": "a"}
        )


if __name__ == "__main__":
    unittest.main()
