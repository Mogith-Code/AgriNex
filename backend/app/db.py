"""Where records are kept: Firestore, or memory for development.

Both have the same few calls, so the rest of the backend does not know the difference.
A record is a dict with an `id`-like key of its own. Collections may be nested: "notifications/{uid}/items".
"""
import copy
import threading


def good_id(id) -> bool:
    """Ids can come from a request. A slash would point to another collection."""
    return isinstance(id, str) and 0 < len(id) <= 700 and "/" not in id and id not in (".", "..") and not (id.startswith("__") and id.endswith("__"))


class Memory:
    """Forgets everything when the backend stops."""

    def __init__(self):
        self._data: dict[str, dict[str, dict]] = {}
        self._lock = threading.RLock()

    def get(self, col: str, id: str) -> dict | None:
        with self._lock:
            return copy.deepcopy(self._data.get(col, {}).get(id))

    def find(self, col: str, newest: str | None = None, limit: int | None = None, **equal) -> list[dict]:
        """Records where every given field is equal. `newest` sorts by that field, newest first."""
        with self._lock:
            found = [copy.deepcopy(d) for d in self._data.get(col, {}).values() if all(k in d and d[k] == v for k, v in equal.items())]
        if newest:
            found.sort(key=lambda d: d[newest], reverse=True)
        return found[:limit]

    def put(self, col: str, id: str, doc: dict):
        with self._lock:
            self._data.setdefault(col, {})[id] = copy.deepcopy(doc)

    def patch(self, col: str, id: str, change: dict):
        """Changes some fields. Makes the record when it is not there."""
        with self._lock:
            self._data.setdefault(col, {}).setdefault(id, {}).update(copy.deepcopy(change))

    def delete(self, col: str, id: str):
        with self._lock:
            self._data.get(col, {}).pop(id, None)

    def run(self, work):
        """Runs `work(tx)` as one step: all of it is saved, or nothing. Read first, then write (a Firestore rule)."""
        with self._lock:
            tx = _MemoryStep(self)
            result = work(tx)
            for call, *args in tx.writes:
                call(*args)
            return result


class _MemoryStep:
    def __init__(self, db: Memory):
        self._db, self.writes = db, []

    def _reading(self):
        if self.writes:
            raise RuntimeError("Firestore needs all reads before the first write")

    def get(self, *args):
        self._reading()
        return self._db.get(*args)

    def find(self, *args, **equal):
        self._reading()
        return self._db.find(*args, **equal)

    def put(self, *args):
        self.writes.append((self._db.put, *args))

    def patch(self, *args):
        self.writes.append((self._db.patch, *args))

    def delete(self, *args):
        self.writes.append((self._db.delete, *args))


class Cloud:
    """Cloud Firestore, with the service account of Cloud Run."""

    def __init__(self, project: str):
        self._project, self._made, self._lock = project, None, threading.Lock()

    @property
    def _client(self):
        # Made at the first call, so the service can start and answer /health without a database.
        with self._lock:
            if self._made is None:
                from google.cloud import firestore
                self._made = firestore.Client(project=self._project)
            return self._made

    def _ref(self, col: str, id: str):
        return self._client.collection(col).document(id)

    def get(self, col, id, _tx=None):
        return self._ref(col, id).get(transaction=_tx).to_dict() if good_id(id) else None

    def find(self, col, newest=None, limit=None, _tx=None, **equal):
        from google.cloud import firestore
        q = self._client.collection(col)
        for k, v in equal.items():
            q = q.where(filter=firestore.FieldFilter(k, "==", v))
        # A sort together with a filter would need its own index, so that one is sorted here.
        if newest and not equal:
            q = q.order_by(newest, direction=firestore.Query.DESCENDING)
            if limit:
                q = q.limit(limit)
        found = [d.to_dict() for d in q.stream(transaction=_tx)]
        if newest and equal:
            found.sort(key=lambda d: d[newest], reverse=True)
        return found[:limit]

    def put(self, col, id, doc):
        self._ref(col, id).set(doc)

    def patch(self, col, id, change):
        self._ref(col, id).set(change, merge=True)

    def delete(self, col, id):
        self._ref(col, id).delete()

    def run(self, work):
        from google.cloud import firestore
        # Firestore may call `work` again when another request changed the same records.
        return firestore.transactional(lambda t: work(_CloudStep(self, t)))(self._client.transaction())


class _CloudStep:
    def __init__(self, db: Cloud, t):
        self._db, self._t = db, t

    def get(self, *args):
        return self._db.get(*args, _tx=self._t)

    def find(self, *args, **equal):
        return self._db.find(*args, _tx=self._t, **equal)

    def put(self, col, id, doc):
        self._t.set(self._db._ref(col, id), doc)

    def patch(self, col, id, change):
        self._t.set(self._db._ref(col, id), change, merge=True)

    def delete(self, col, id):
        self._t.delete(self._db._ref(col, id))
