# SPDX-License-Identifier: GPL-3.0-or-later
"""Reading object tables: things kept one row each in a CSV file in the
data folder's ``tables/`` folder, such as the food list in
``tables/foods.csv``. See "Object tables" in ``docs/data-format.md``.

A sync tool may leave a conflict copy beside a table (two devices
changed it at once), such as ``foods.sync-conflict-….csv``. It is read
too: of a row in both, the one changed last (``updated_at``) counts, as
in the app.
"""

from pathlib import Path

import pandas as pd


def read_table(folder, file_name):
    """The rows of the table ``file_name`` in ``folder/tables/``, as a
    list of dictionaries of column to text (empty for not known), with
    any conflict copies merged in. An empty list when there is no table.
    """
    tables = Path(folder) / "tables"
    if not tables.is_dir():
        return []
    base = file_name.split(".")[0]
    names = sorted(
        path for path in tables.iterdir()
        if path.is_file()
        and not path.name.startswith(".")
        and path.name.startswith(base)
        and path.suffix.lower() == ".csv"
    )
    # The table itself first, so a copy only wins with a newer change.
    names.sort(key=lambda path: path.name != file_name)
    rows = {}
    for path in names:
        frame = pd.read_csv(path, dtype=str, keep_default_na=False)
        id_column = frame.columns[0]
        for row in frame.to_dict("records"):
            row_id = row.get(id_column, "")
            if not row_id:
                continue
            known = rows.get(row_id)
            if known is None or _changed_after(row, known):
                rows[row_id] = row
    return list(rows.values())


def _changed_after(row, than):
    """Whether ``row`` was changed after ``than``, by ``updated_at``."""
    time = pd.to_datetime(row.get("updated_at") or None, utc=True, errors="coerce")
    than_time = pd.to_datetime(than.get("updated_at") or None, utc=True, errors="coerce")
    if pd.isna(time):
        return False
    return pd.isna(than_time) or time > than_time
