import json
import threading
import unittest
import urllib.error
import urllib.request

from app import server


class AppTest(unittest.TestCase):
    def setUp(self):
        self.srv = server(port=0)  # any free port
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.addCleanup(self.srv.server_close)
        self.addCleanup(self.srv.shutdown)
        self.url = f"http://127.0.0.1:{self.srv.server_port}"

    def test_health_answers_ok(self):
        with urllib.request.urlopen(self.url + "/health") as r:
            self.assertEqual(r.status, 200)
            self.assertEqual(json.load(r), {"status": "ok"})

    def test_other_paths_are_not_found(self):
        with self.assertRaises(urllib.error.HTTPError) as e:
            urllib.request.urlopen(self.url + "/nope")
        self.assertEqual(e.exception.code, 404)


if __name__ == "__main__":
    unittest.main()
