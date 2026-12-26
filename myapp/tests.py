from unittest.mock import patch

from django.db import OperationalError
from django.test import TestCase


class ServiceEndpointTests(TestCase):
    def test_home(self):
        self.assertContains(self.client.get("/"), "WebStarter")

    def test_health(self):
        response = self.client.get("/healthz")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ok"})

    def test_readiness(self):
        response = self.client.get("/readyz")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"status": "ready"})

    def test_liveness_remains_available_during_database_failure(self):
        with patch("myapp.views.connection.cursor", side_effect=OperationalError):
            with self.assertLogs("myapp.views", level="WARNING"):
                response = self.client.get("/readyz")
            self.assertEqual(response.status_code, 503)
            self.assertEqual(response.json(), {"status": "unavailable"})
            self.assertEqual(self.client.get("/healthz").status_code, 200)
