import base64
import json
import netrc
import os
import sys
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import ProxyHandler, Request, build_opener


hub_url = os.environ["HUB_URL"].rstrip("/")
hub_host = urlsplit(hub_url).hostname
role_name = os.environ["HUB_ROLE"]
account_name = os.environ["HUB_ACCOUNT"]
scopes = sorted(set(json.loads(os.environ["HUB_SCOPES"])))
client = build_opener(ProxyHandler({}))


def hub(method, resource, auth, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    request = Request(
        f"{hub_url}/{resource}",
        data=data,
        headers={"Content-Type": "application/json"},
        method=method,
    )
    request.add_unredirected_header("Authorization", auth)
    try:
        with client.open(request, timeout=15) as response:
            body = response.read()
            return json.loads(body) if body else None
    except HTTPError as error:
        raise RuntimeError(f"{method} /{resource} returned HTTP {error.code}") from None
    except URLError:
        raise RuntimeError(f"Could not connect to Hub for {method} /{resource}") from None


def named_item(items, name):
    matches = [item for item in items if item["name"] == name]
    if len(matches) > 1:
        raise RuntimeError(f"Multiple Hub records are named {name}")
    return matches[0] if matches else None


def reconcile(auth):
    role = named_item(hub("GET", "roles", auth), role_name)
    desired_role = {"name": role_name, "scopes": scopes}
    if role is None:
        role = hub("POST", "roles", auth, desired_role)
    elif sorted(role["scopes"]) != scopes:
        hub("PUT", f"roles/{role['id']}", auth, desired_role)

    account = named_item(hub("GET", "serviceaccounts", auth), account_name)
    roles = [{"id": role["id"]}]
    if account is None:
        account = hub("POST", "serviceaccounts", auth, {"name": account_name, "roles": roles})
    elif [ref["id"] for ref in account["roles"]] != [role["id"]]:
        # Preserve the subject because existing tokens are issued for it.
        hub(
            "PUT",
            f"serviceaccounts/{account['id']}",
            auth,
            {
                "name": account_name,
                "subject": account["subject"],
                "description": account["description"],
                "roles": roles,
            },
        )

    print(f"Hub role {role_name}: {role['id']}")
    print(f"Hub service account {account_name}: {account['id']}")


credentials = netrc.netrc("/var/run/hub-bootstrap/netrc").authenticators(hub_host)
if credentials is None:
    sys.exit(f"The bootstrap netrc has no credentials for {hub_host}")
username, _, password = credentials
authorization = "Basic " + base64.b64encode(f"{username}:{password}".encode()).decode()
try:
    reconcile(authorization)
except RuntimeError as error:
    sys.exit(str(error))
