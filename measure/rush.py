"""Ten times the people. Used together with the load test of the website, for the 639 that come on top of the usual 71.

There are only 71 made-up members of staff, so ten people share one account here, and each account signs in once. That
is also closer to real life: a rush in the morning comes from people who are signed in already.
"""

import threading
import time

import locustfile
from locustfile import Dispatcher, Technician  # noqa: F401  locust looks for them here

cookies, lock = {}, threading.Lock()


def sign_in(self, name):
    self.client.headers["Origin"] = self.host
    with lock:
        if name not in cookies:
            # Without this the wrong start of one person would count for ten people until the end.
            while not self.client.post("/api/sign-in", json={"email": f"{name}@example.com", "password": locustfile.PASSWORD}, name="sign in").ok:
                time.sleep(2)
            cookies[name] = self.client.cookies.get_dict()
    self.client.cookies.update(cookies[name])


locustfile.Staff.sign_in = sign_in
