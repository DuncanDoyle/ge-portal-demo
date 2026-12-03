# Gloo Portal smoke tests

Playwright tests that check a Gloo Portal build on a local kind cluster before a release. They cover the paths a patch release usually touches: rendering API products (including a large Swagger 2.0 doc that Portal converts to OpenAPI 3), API keys and Try it out through the gateway, the admin UI pages, and the custom CSS check in the admin server.

| Test | What it checks |
|---|---|
| Petstore Product shows all 4 operations | The product list and a small product page render |
| Kubernetes API (large doc) shows all 865 operations | A 3 MB Swagger 2.0 doc converts and renders |
| Try it out without an API key returns 401 | The gateway enforces the API key plan |
| An API key created in the portal works in Try it out | Creating a key on the API Keys page, then a 200 through the gateway |
| Every admin UI page loads without console errors | All pages in the admin UI navigation |
| Custom CSS | Invalid CSS is rejected (gRPC status 3), valid CSS is saved and shows on the portal, then it is reset |

## Requirements

`kind`, `kubectl`, `helm`, `docker`, Node.js 20 or later, and `htpasswd`. For `load-dev-portal-images.sh` also Go and Yarn, at the versions the dev-portal checkout asks for.

## Run

1. Create the cluster with Gloo Edge 1.19.28 and the released Portal (default 1.4.20; set `PORTAL_VERSION` for another):

   ```bash
   export GLOO_LICENSE_KEY=...   # a Gloo Edge Enterprise license
   export PORTAL_PW=...          # any password; dev1 and dev2 get it
   ./setup/create-cluster.sh
   ```

2. Optional: replace Portal with images built from a dev-portal checkout, for example a release branch:

   ```bash
   ./setup/load-dev-portal-images.sh ~/src/dev-portal v1421rc
   ```

3. Run the tests. `run.sh` opens the port-forwards, runs Playwright and closes them again:

   ```bash
   ./run.sh
   npx playwright show-report   # screenshots of every test
   ```

The scripts use the cluster `portal-smoke` and the kubeconfig `.kubeconfig` in this folder, so `~/.kube/config` stays untouched. Set `CLUSTER` and `KUBECONFIG_FILE` to use another cluster.

For a manual check, keep the port-forwards from `run.sh` open (or start them yourself): the portal is at http://petstore.localhost:18080 (log in as `dev1`) and the admin UI at http://localhost:18081.

## Known problems

- **Expired license:** the Portal controller crash-loops with `Error: license expired`. Replace the `license` secret in `gloo-portal`, then restart the controller.
- **Cold start:** after `docker start` of a stopped kind node, the `gloo` pod can fail once because the API server isn't ready. Restart `deploy/gloo`, `deploy/extauth` and `deploy/rate-limit`.
- **API keys pile up:** every run adds a Petstore key for dev1. This is harmless: the test checks that the list grows by one, then calls the API with the last key in the list.
- **Try it out needs a login:** anonymous visitors don't get the Try it out button.
