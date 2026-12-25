from app.notices import Notices
from conftest import new_db
from fastapi import BackgroundTasks

A, B = {"X-Dev-User": "na"}, {"X-Dev-User": "nb"}


class Phone:
    def __init__(self, gone=False, broken=False):
        self.got, self.gone, self.broken = [], gone, broken

    def send(self, token, notice):
        if self.broken:
            raise OSError("no internet")
        self.got.append((token, notice["type"]))
        return not self.gone


def test_push_follows_the_settings():
    phone = Phone()
    n = Notices(new_db(), phone)
    n.add_phone("u", "phone-1", ["watering"])
    for kind in ("watering", "payment", "expert"):
        n.push("u", n.add("u", kind, "t", "d"))
    assert [k for _, k in phone.got] == ["watering", "expert"]
    assert len(n.list("u")) == 3  # the list has all of them


def test_old_phones_and_errors():
    n = Notices(new_db(), Phone(gone=True))
    n.add_phone("u", "phone-1", ["soil"])
    n.push("u", n.add("u", "soil", "t", "d"))
    assert n.phones("u") == []
    n = Notices(new_db(), Phone(broken=True))
    n.add_phone("u", "phone-1", ["soil"])
    n.push("u", n.add("u", "soil", "t", "d"))  # must not raise


def test_the_same_notice_is_kept_once():
    n = Notices(new_db())
    for _ in range(2):
        n.tell(BackgroundTasks(), "u", "expert", "t", "d", "scan-1")
    assert len(n.list("u")) == 1


def test_a_phone_belongs_to_one_person(api):
    token = {"token": "phone-token-123", "alerts": ["soil"]}
    assert api.post("/v1/push-token", json=token, headers=A).status_code == 204
    assert api.post("/v1/push-token", json=token, headers=B).status_code == 204
    assert api.post("/v1/push-token", json={**token, "alerts": ["x"]}, headers=A).status_code == 422
    assert api.post("/v1/push-token/remove", json=token, headers=B).status_code == 204
    assert api.get("/v1/notifications", headers=A).json() == []
