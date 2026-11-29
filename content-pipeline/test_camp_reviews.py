import tempfile
import unittest
from pathlib import Path

from pipeline import CampReviews, PipelineError


class ReviewTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.review = CampReviews(Path(tmp.name))
        self.src = self.review.inbox / "garden"
        self.src.mkdir(parents=True)

    def submission(self, names, decision):
        for name in names:
            (self.src / name).write_bytes(name.encode())
        batch, = self.review.state()["batches"]
        return dict(id=batch["id"], revision=batch["revision"],
                    cards={name: dict(decision=decision, note="") for name in names})

    def test_final_and_retry(self):
        body = self.submission(["01-a.png", "02-b.png", "03-c.png"], "approve")
        self.review.sheet("garden").write_bytes(b"preview")
        record = self.review.submit(body)
        self.assertEqual(self.review.submit(body), record)
        self.assertEqual(self.review.state(), {"batches": [], "history": [record]})
        self.assertTrue((self.review.root / "camp-png-final/garden/02-b.png").is_file())

    def test_mixed_and_required_comment(self):
        body = self.submission(["01-a.png", "02-b.png", "03-c.png"], "approve")
        body["cards"]["01-a.png"]["decision"] = "revise"
        with self.assertRaises(PipelineError):
            self.review.submit(body)
        body["cards"]["01-a.png"]["note"] = "Убрать полоску"
        record = self.review.submit(body)
        self.assertEqual(record["destination"], "in-progress/garden")
        self.assertEqual(self.review.state()["history"][0]["cards"], body["cards"])

    def test_changed_source_and_design_choice(self):
        body = self.submission(["1.png", "2.png"], "select")
        with self.assertRaises(PipelineError):
            self.review.submit(body)
        body["cards"]["2.png"]["decision"] = "drop"
        (self.src / "2.png").write_bytes(b"changed")
        with self.assertRaises(PipelineError):
            self.review.submit(body)
        body["revision"] = self.review.state()["batches"][0]["revision"]
        self.assertEqual(self.review.submit(body)["destination"], "in-progress/garden")
