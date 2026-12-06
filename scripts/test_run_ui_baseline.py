import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))

import run_ui_baseline as subject  # noqa: E402


class SourceSnapshotTests(unittest.TestCase):
    def test_all_declared_source_files_exist(self):
        missing = [
            path
            for path in subject.SOURCE_FILES
            if not (subject.REPO / path).is_file()
        ]
        self.assertEqual([], missing)

    def test_tracks_focus_chain_history_renderer(self):
        self.assertIn('lib/src/focus/focus_chain_history.dart', subject.SOURCE_FILES)

    def test_no_removed_legacy_sources_are_tracked(self):
        # 这些页面与转换器已删除；清单若还指向它们，基线会在 source_snapshot
        # 里直接抛 FileNotFoundError。
        removed = (
            'lib/src/focus/focus_month_page.dart',
            'lib/src/national_focus/national_focus_reconciliation_page.dart',
            'lib/src/sync/legacy_cloud_snapshot.dart',
            'lib/src/profile/focus_statistics_page.dart',
            'lib/src/auth/admin_password_reset_card.dart',
            'lib/src/auth/admin_user_lifecycle_card.dart',
        )
        tracked = set(subject.SOURCE_FILES)
        self.assertEqual([], [path for path in removed if path in tracked])

    def test_tracks_self_service_change_password_page(self):
        # 修改密码是本阶段新增的账号自助页：基线清单必须覆盖它，
        # 否则渲染输入的快照会缺一块。
        self.assertIn(
            'lib/src/profile/change_password_page.dart', subject.SOURCE_FILES
        )

    def test_tracks_personal_memory_pages(self):
        # 个人记忆的查看/编辑页与 15 版历史页是本阶段新增界面：基线清单
        # 必须覆盖两者，否则渲染输入快照会漏掉新增状态。
        self.assertIn(
            'lib/src/personal_memory/personal_memory_page.dart',
            subject.SOURCE_FILES,
        )
        self.assertIn(
            'lib/src/personal_memory/personal_memory_history_page.dart',
            subject.SOURCE_FILES,
        )

    def test_tracks_personal_memory_rendering_inputs(self):
        # 仓储类型决定页面状态分支，错误文案决定离线提示；两者都是新增
        # 个人记忆截图的渲染输入，必须进入快照。
        self.assertIn(
            'lib/src/personal_memory/personal_memory_repository.dart',
            subject.SOURCE_FILES,
        )
        self.assertIn(
            'lib/src/personal_memory/personal_memory_error_text.dart',
            subject.SOURCE_FILES,
        )

    def test_sha256_missing_path_raises(self):
        with tempfile.TemporaryDirectory() as directory:
            missing = Path(directory) / 'missing.dart'
            with self.assertRaises(FileNotFoundError):
                subject.sha256(missing)

    def test_snapshot_missing_path_raises(self):
        with mock.patch.object(
            subject, 'SOURCE_FILES', ('does-not-exist/source.dart',)
        ):
            with self.assertRaises(FileNotFoundError):
                subject.source_snapshot()

    def test_non_strict_snapshot_marks_missing_source(self):
        with mock.patch.object(
            subject, 'SOURCE_FILES', ('does-not-exist/source.dart',)
        ):
            snapshot = subject.source_snapshot(strict=False)
        self.assertEqual(
            subject.MISSING_SOURCE, snapshot['does-not-exist/source.dart']
        )


if __name__ == '__main__':
    unittest.main()
