# VPS inspection

Generated: 2027-01-02T05:55:58+00:00

## Host
Linux chat-20260107-1525 6.8.0-1049-oracle #50~22.04.1-Ubuntu SMP Mon Apr  6 05:34:28 UTC 2026 aarch64 aarch64 aarch64 GNU/Linux
arch: aarch64
os: Ubuntu 22.04.5 LTS
hostname: chat-20260107-1525

## Resources
4
               total        used        free      shared  buff/cache   available
Mem:            23Gi       3.8Gi       622Mi        85Mi        18Gi        19Gi
Swap:             0B          0B          0B
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda1        45G   35G   11G  77% /
Filesystem      Size  Used Avail Use% Mounted on
/dev/sda1        45G   35G   11G  77% /
disk_pressure: normal (77%)
 05:55:58 up 245 days, 15:46,  1 user,  load average: 0.22, 0.26, 0.27

### Top disk consumers (best-effort, runner-readable paths)
4.0K	/var/lib/docker
4.0K	/var/lib/rancher/k3s/agent
4.0K	/var/lib/rancher/k3s/server
4.0K	/var/lib/rancher/k3s/storage
4.0K	/var/log/dist-upgrade
4.0K	/var/log/landscape
4.0K	/var/log/letsencrypt
4.0K	/var/log/private
4.0K	/var/log/unattended-upgrades
12K	/var/log/pods
80K	/var/log/unified-monitoring-agent
88K	/var/log/containers
168K	/var/log/apt
21M	/var/log/oracle-cloud-agent
236M	/var/lib/rancher/k3s
236M	/var/lib/rancher/k3s/data
3.1G	/var/log/journal
3.3G	/var/log
1196853 /opt/actions-runner/bin/Runner.Listener run --startuptype service
● actions.runner.phanthienquoc-platform-infra.platform-k3s-01.service - GitHub Actions Runner (phanthienquoc-platform-infra.platform-k3s-01)
     Loaded: loaded (/etc/systemd/system/actions.runner.phanthienquoc-platform-infra.platform-k3s-01.service; enabled; vendor preset: enabled)
     Active: active (running) since Sat 2027-01-02 01:40:52 UTC; 4h 15min ago
   Main PID: 1196843 (runsvc.sh)
      Tasks: 56 (limit: 28686)
     Memory: 654.1M
        CPU: 12min 48.228s
     CGroup: /system.slice/actions.runner.phanthienquoc-platform-infra.platform-k3s-01.service
             ├─1196843 /bin/bash /opt/actions-runner/runsvc.sh
             ├─1196846 ./externals/node24/bin/node ./bin/RunnerService.js
             ├─1196853 /opt/actions-runner/bin/Runner.Listener run --startuptype service
             ├─1406441 sudo /usr/local/sbin/platform-kubectl port-forward -n microfe-platform svc/microfe-ws 18080:8080
runner_service: active
runner_service_enabled: enabled
runner_policy: platform-kubectl policy: rollout-status-v18-doc-truyen

## Docker
Docker version 29.1.3, build f52814d
Server=29.1.3 RootDir=/var/lib/docker
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          23        12        15.04GB   8.675GB (57%)
Containers      13        12        2.089MB   4.096kB (0%)
Local Volumes   5         3         66.23MB   66.18MB (99%)
Build Cache     66        0         4.149GB   669.6MB

## Updates
Listing...
apparmor/jammy-updates 3.0.4-2ubuntu2.5 arm64 [upgradable from: 3.0.4-2ubuntu2.4]
containerd.io/jammy 2.4.3-1~ubuntu.22.04~jammy arm64 [upgradable from: 2.2.1-1~ubuntu.22.04~jammy]
distro-info/jammy-updates 1.1ubuntu0.3 arm64 [upgradable from: 1.1ubuntu0.2]
docker-buildx-plugin/jammy 0.39.1-1~ubuntu.22.04~jammy arm64 [upgradable from: 0.30.1-1~ubuntu.22.04~jammy]
docker-ce-cli/jammy 5:29.10.2-1~ubuntu.22.04~jammy arm64 [upgradable from: 5:29.1.3-1~ubuntu.22.04~jammy]
docker-ce-rootless-extras/jammy 5:29.10.2-1~ubuntu.22.04~jammy arm64 [upgradable from: 5:29.1.3-1~ubuntu.22.04~jammy]
docker-ce/jammy 5:29.10.2-1~ubuntu.22.04~jammy arm64 [upgradable from: 5:29.1.3-1~ubuntu.22.04~jammy]
docker-compose-plugin/jammy 5.8.1-1~ubuntu.22.04~jammy arm64 [upgradable from: 5.0.1-1~ubuntu.22.04~jammy]
fwupd/jammy-updates 2.0.20-1ubuntu2~22.04.2 arm64 [upgradable from: 1.7.9-1~22.04.3]
iproute2/jammy-updates 5.15.0-1ubuntu2.2 arm64 [upgradable from: 5.15.0-1ubuntu2]
landscape-common/jammy-updates 26.02.2-0ubuntu1~22.04.1 arm64 [upgradable from: 23.02-0ubuntu1~22.04.6]
libapparmor1/jammy-updates 3.0.4-2ubuntu2.5 arm64 [upgradable from: 3.0.4-2ubuntu2.4]
libaudit-common/jammy-updates 1:3.0.7-1ubuntu0.1 all [upgradable from: 1:3.0.7-1build1]
libaudit1/jammy-updates 1:3.0.7-1ubuntu0.1 arm64 [upgradable from: 1:3.0.7-1build1]
libglib2.0-0/jammy-updates 2.72.4-0ubuntu2.11 arm64 [upgradable from: 2.72.4-0ubuntu2.10]
libglib2.0-bin/jammy-updates 2.72.4-0ubuntu2.11 arm64 [upgradable from: 2.72.4-0ubuntu2.10]
libglib2.0-data/jammy-updates 2.72.4-0ubuntu2.11 all [upgradable from: 2.72.4-0ubuntu2.10]
libjcat1/jammy-updates 0.2.3-1~ubuntu0.22.04.1 arm64 [upgradable from: 0.1.9-1]
libldap-2.5-0/jammy-updates 2.5.20+dfsg-0ubuntu0.22.04.1 arm64 [upgradable from: 2.5.19+dfsg-0ubuntu0.22.04.1]
libldap-common/jammy-updates 2.5.20+dfsg-0ubuntu0.22.04.1 all [upgradable from: 2.5.19+dfsg-0ubuntu0.22.04.1]
libnetplan0/jammy-updates 0.107.1-3ubuntu0.22.04.5 arm64 [upgradable from: 0.106.1-7ubuntu0.22.04.4]
libnftables1/jammy-updates 1.0.2-1ubuntu3.1 arm64 [upgradable from: 1.0.2-1ubuntu3]
libxmlb2/jammy-updates 0.3.24-1~ubuntu0.22.04.1 arm64 [upgradable from: 0.3.6-2build1]
lshw/jammy-updates 02.19.git.2021.06.19.996aaad9c7-2ubuntu0.22.04.1 arm64 [upgradable from: 02.19.git.2021.06.19.996aaad9c7-2build1]
nano/jammy-updates 6.2-1ubuntu0.3 arm64 [upgradable from: 6.2-1ubuntu0.2]
netplan.io/jammy-updates 0.107.1-3ubuntu0.22.04.5 arm64 [upgradable from: 0.106.1-7ubuntu0.22.04.4]
nftables/jammy-updates 1.0.2-1ubuntu3.1 arm64 [upgradable from: 1.0.2-1ubuntu3]
open-vm-tools/jammy-updates 2:12.3.5-3~ubuntu0.22.04.4 arm64 [upgradable from: 2:12.3.5-3~ubuntu0.22.04.3]
python3-attr/jammy-updates 21.2.0-1ubuntu1 all [upgradable from: 21.2.0-1]
python3-distro-info/jammy-updates 1.1ubuntu0.3 all [upgradable from: 1.1ubuntu0.2]
python3-distupgrade/jammy-updates 1:22.04.21 all [upgradable from: 1:22.04.20]
snapd/jammy-updates 2.78+ubuntu22.04 arm64 [upgradable from: 2.76.3+ubuntu22.04.1]
tmux/jammy-updates 3.2a-4ubuntu0.4 arm64 [upgradable from: 3.2a-4ubuntu0.2]
ubuntu-advantage-tools/jammy-updates 38ubuntu0~22.04 all [upgradable from: 37.2ubuntu~22.04.1]
ubuntu-minimal/jammy-updates 1.481.5 arm64 [upgradable from: 1.481.4]
ubuntu-pro-client-l10n/jammy-updates 38ubuntu0~22.04 arm64 [upgradable from: 37.2ubuntu~22.04.1]
ubuntu-pro-client/jammy-updates 38ubuntu0~22.04 arm64 [upgradable from: 37.2ubuntu~22.04.1]
ubuntu-release-upgrader-core/jammy-updates 1:22.04.21 all [upgradable from: 1:22.04.20]
ubuntu-server/jammy-updates 1.481.5 arm64 [upgradable from: 1.481.4]
ubuntu-standard/jammy-updates 1.481.5 arm64 [upgradable from: 1.481.4]
xfsprogs/jammy-updates 5.13.0-1ubuntu2.2 arm64 [upgradable from: 5.13.0-1ubuntu2.1]
restart_required: yes

## K3s
Client Version: v1.36.3+k3s1
Kustomize Version: v5.8.1
NAME         STATUS   ROLES           AGE    VERSION        INTERNAL-IP   EXTERNAL-IP   OS-IMAGE             KERNEL-VERSION              CONTAINER-RUNTIME
tce-k3s-01   Ready    control-plane   133d   v1.36.3+k3s1   10.0.0.120    <none>        Ubuntu 22.04.5 LTS   6.8.0-1049-oracle (arm64)   containerd://2.3.2-k3s2
Active platform namespaces:
NAME               STATUS   AGE
cert-manager       Active   129d
default            Active   133d
k3s-debug          Active   86d
kube-node-lease    Active   133d
kube-public        Active   133d
kube-system        Active   133d
microfe-platform   Active   88d
tce-prod           Active   133d
Pods in active platform namespaces:
-- namespace default --
-- namespace kube-node-lease --
-- namespace kube-public --
-- namespace kube-system --
NAME                                      READY   STATUS      RESTARTS       AGE    IP          NODE         NOMINATED NODE   READINESS GATES
coredns-54996dc9b4-d68pf                  1/1     Running     0              133d   10.42.0.6   tce-k3s-01   <none>           <none>
helm-install-traefik-crd-mq7w8            0/1     Completed   0              133d   10.42.0.3   tce-k3s-01   <none>           <none>
helm-install-traefik-s2twj                0/1     Completed   1 (133d ago)   133d   10.42.0.2   tce-k3s-01   <none>           <none>
local-path-provisioner-58d557dc48-jbhhp   1/1     Running     1 (133d ago)   133d   10.42.0.5   tce-k3s-01   <none>           <none>
metrics-server-6dc596dfb8-s2bzm           1/1     Running     0              133d   10.42.0.4   tce-k3s-01   <none>           <none>
svclb-traefik-859779c1-7bwx2              2/2     Running     0              133d   10.42.0.7   tce-k3s-01   <none>           <none>
traefik-59b7647586-gml84                  1/1     Running     0              133d   10.42.0.8   tce-k3s-01   <none>           <none>
-- namespace cert-manager --
NAME                                      READY   STATUS    RESTARTS       AGE    IP            NODE         NOMINATED NODE   READINESS GATES
cert-manager-75b96c9588-lgn7d             1/1     Running   0              129d   10.42.0.98    tce-k3s-01   <none>           <none>
cert-manager-cainjector-b644b66f7-l8jdq   1/1     Running   1 (129d ago)   129d   10.42.0.100   tce-k3s-01   <none>           <none>
cert-manager-webhook-76d97df888-wwq49     1/1     Running   0              129d   10.42.0.99    tce-k3s-01   <none>           <none>
-- namespace microfe-platform --
NAME                                READY   STATUS    RESTARTS   AGE     IP            NODE         NOMINATED NODE   READINESS GATES
microfe-auth-5dcf4b74b-qdd24        1/1     Running   0          4h43m   10.42.0.134   tce-k3s-01   <none>           <none>
microfe-auth-web-684d77865c-tjjlq   1/1     Running   0          158m    10.42.0.145   tce-k3s-01   <none>           <none>
microfe-shell-7b44b44dfb-ln4sw      1/1     Running   0          62d     10.42.0.153   tce-k3s-01   <none>           <none>
microfe-ws-5bc979dd77-txd28         1/1     Running   0          62d     10.42.0.152   tce-k3s-01   <none>           <none>
mrcute-intro-6fd77b5495-tf6xj       1/1     Running   0          36d     10.42.0.213   tce-k3s-01   <none>           <none>
nats-7bc8d9f768-q682m               1/1     Running   0          85d     10.42.0.178   tce-k3s-01   <none>           <none>
-- namespace tce-prod --
NAME                            READY   STATUS    RESTARTS   AGE   IP            NODE         NOMINATED NODE   READINESS GATES
tce-frontend-799fcfcccd-jl4vz   1/1     Running   0          21m   10.42.0.162   tce-k3s-01   <none>           <none>
tce-service-696c6c64b5-hbs8x    1/1     Running   0          21m   10.42.0.163   tce-k3s-01   <none>           <none>
-- namespace k3s-debug --

### Pod imageID evidence
kube-system	coredns-54996dc9b4-d68pf	container	coredns	docker.io/rancher/mirrored-coredns-coredns:1.14.6	docker.io/rancher/mirrored-coredns-coredns@sha256:900f9c109f7a33545d3c811516e8376df9019147b750f5ce3e254468769176ea	true	0
kube-system	helm-install-traefik-crd-mq7w8	container	helm	docker.io/rancher/klipper-helm:v0.13.3-build20260727	docker.io/rancher/klipper-helm@sha256:5425a2b4613d2458dbdff99218e8d487ebb59c20e7a941f061c0777070f0aac1	false	0
kube-system	helm-install-traefik-s2twj	container	helm	docker.io/rancher/klipper-helm:v0.13.3-build20260727	docker.io/rancher/klipper-helm@sha256:5425a2b4613d2458dbdff99218e8d487ebb59c20e7a941f061c0777070f0aac1	false	1
kube-system	local-path-provisioner-58d557dc48-jbhhp	container	local-path-provisioner	docker.io/rancher/local-path-provisioner:v0.0.36	docker.io/rancher/local-path-provisioner@sha256:1eba82e9c386038b4af6d69cca7519fac738c28c42735ed48ce70c882ad0d80f	true	1
kube-system	metrics-server-6dc596dfb8-s2bzm	container	metrics-server	docker.io/rancher/mirrored-metrics-server:v0.9.0	docker.io/rancher/mirrored-metrics-server@sha256:d9862115e7c7881280d3d75ca26bda8ffc0fc213315979575bf23ce9826205c0	true	0
kube-system	svclb-traefik-859779c1-7bwx2	container	lb-tcp-443	docker.io/rancher/klipper-lb:v0.4.17	docker.io/rancher/klipper-lb@sha256:910944bb0bd94f060a82a56ca1ea1c577d3e49b3473a093a47a985f32e92d94a	true	0
kube-system	svclb-traefik-859779c1-7bwx2	container	lb-tcp-80	docker.io/rancher/klipper-lb:v0.4.17	docker.io/rancher/klipper-lb@sha256:910944bb0bd94f060a82a56ca1ea1c577d3e49b3473a093a47a985f32e92d94a	true	0
kube-system	traefik-59b7647586-gml84	container	traefik	docker.io/rancher/mirrored-library-traefik:3.7.8	docker.io/rancher/mirrored-library-traefik@sha256:4299bbed850421258fc5448c2e0e6ad350981d4d335a68de11b92448aedbefe5	true	0
cert-manager	cert-manager-75b96c9588-lgn7d	container	cert-manager-controller	quay.io/jetstack/cert-manager-controller:v1.21.1	quay.io/jetstack/cert-manager-controller@sha256:416a2d76870d996460e62bd7f521bf14fa017be9e3e904aab92163a331fcb61a	true	0
cert-manager	cert-manager-cainjector-b644b66f7-l8jdq	container	cert-manager-cainjector	quay.io/jetstack/cert-manager-cainjector:v1.21.1	quay.io/jetstack/cert-manager-cainjector@sha256:ccf6b919ec0500745a47a910118f834f9636d0aac1ff221245cd2557ed8c7c98	true	1
cert-manager	cert-manager-webhook-76d97df888-wwq49	container	cert-manager-webhook	quay.io/jetstack/cert-manager-webhook:v1.21.1	quay.io/jetstack/cert-manager-webhook@sha256:d8b3961b51c8c7320633f8208dc46bf88aa13804d0f7cbe48a096b2c523cee42	true	0
microfe-platform	microfe-auth-5dcf4b74b-qdd24	container	auth	sha256:c4566dffa7ee01bba425448827c06ec376ae32b5ff3db06f613475ecb85d981b	ghcr.io/phanthienquoc/auth-service/auth@sha256:81645012137c98333e7bfd3db8124f5320f81bea1e7bfd588a1bd6fd781b20f6	true	0
microfe-platform	microfe-auth-web-684d77865c-tjjlq	container	web	sha256:87ac2bcad17382a85ba196cba713fed99284e23e60aa9ce2fec5c3da4cfb754d	ghcr.io/phanthienquoc/auth-service/web@sha256:14b10dd6f19452683e56b836e5d591fd34fc6281b9d542ee54b93e96c0455817	true	0
microfe-platform	microfe-shell-7b44b44dfb-ln4sw	container	shell	sha256:d6d34a138c9fb485abe5e70cf0b084e2d8cf482474be71ba0397819b2697f059	ghcr.io/phanthienquoc/microfe-shell@sha256:ae64acc032ce13d046ab78c9628b5b0b308f812b67ddfab7503d91e5a3ed8dcd	true	0
microfe-platform	microfe-ws-5bc979dd77-txd28	container	ws	sha256:a26e88e61c4420c79b2f23d6ca68b0b67880a3423cb773c48094ac77fc72aa99	ghcr.io/phanthienquoc/microfe-ws@sha256:416bc16ade0becf398b0554571f6813985c55dffaf742042a7edef10ca2ea16d	true	0
microfe-platform	mrcute-intro-6fd77b5495-tf6xj	container	nginx	docker.io/nginxinc/nginx-unprivileged:1.27-alpine	docker.io/nginxinc/nginx-unprivileged@sha256:65e3e85dbaed8ba248841d9d58a899b6197106c23cb0ff1a132b7bfe0547e4c0	true	0
microfe-platform	nats-7bc8d9f768-q682m	container	nats	docker.io/library/nats:2.12-alpine	docker.io/library/nats@sha256:b270f5e2428354c0335612694d7dd2fb588148e567a5757fdff325ef9c9332e6	true	0
tce-prod	tce-frontend-799fcfcccd-jl4vz	container	frontend	sha256:a8d5d0b3d08947d0222ab0737d0240e858bb3e33f4b16aa264e52b54e3d9df11	ghcr.io/phanthienquoc/tce-dashboard/web@sha256:21b42e9295ff9fc3393de4a22b8a957bbac8e5fe7e0fb1f44617c39643d48b2b	true	0
tce-prod	tce-service-696c6c64b5-hbs8x	container	service	sha256:2d0aed1921c3ff6933374086497e8a10db7292777978a63ab49b646b4a29f7ff	ghcr.io/phanthienquoc/tce-dashboard/service@sha256:132ce43d8fc109adee8473c27abea7f6952a3e6b31f0022b377ae99e920bd5b8	true	0

### Deployments
NAME                     READY   UP-TO-DATE   AVAILABLE   AGE
coredns                  1/1     1            1           133d
local-path-provisioner   1/1     1            1           133d
metrics-server           1/1     1            1           133d
traefik                  1/1     1            1           133d
NAME                      READY   UP-TO-DATE   AVAILABLE   AGE
cert-manager              1/1     1            1           129d
cert-manager-cainjector   1/1     1            1           129d
cert-manager-webhook      1/1     1            1           129d
NAME               READY   UP-TO-DATE   AVAILABLE   AGE
keycloak           0/0     0            0           77d
microfe-auth       1/1     1            1           88d
microfe-auth-web   1/1     1            1           31d
microfe-shell      1/1     1            1           88d
microfe-ws         1/1     1            1           88d
mrcute-intro       1/1     1            1           36d
nats               1/1     1            1           85d
NAME           READY   UP-TO-DATE   AVAILABLE   AGE
tce-frontend   1/1     1            1           129d
tce-service    1/1     1            1           129d

### Persistent storage inventory
NAME             STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   VOLUMEATTRIBUTESCLASS   AGE   VOLUMEMODE
k3s-debug-logs   Bound    pvc-9aed95ca-8365-46a4-a06a-d8f26d600456   1Gi        RWO            local-path     <unset>                 85d   Filesystem
NAME                                       CAPACITY   ACCESS MODES   RECLAIM POLICY   STATUS   CLAIM                             STORAGECLASS   VOLUMEATTRIBUTESCLASS   REASON   AGE     VOLUMEMODE
pvc-9aed95ca-8365-46a4-a06a-d8f26d600456   1Gi        RWO            Delete           Bound    k3s-debug/k3s-debug-logs          local-path     <unset>                          85d     Filesystem

### Pod failure evidence

### Recent failure events

### TCE service diagnostics (last 2h; redacted)
NAME                           READY   STATUS    RESTARTS   AGE   IP            NODE         NOMINATED NODE   READINESS GATES
tce-service-696c6c64b5-hbs8x   1/1     Running   0          21m   10.42.0.163   tce-k3s-01   <none>           <none>

### CRI image inventory
Images used by active platform namespaces (repo tags, repo digests, image ID, pinned, size bytes):
	ghcr.io/phanthienquoc/auth-service/auth@sha256:81645012137c98333e7bfd3db8124f5320f81bea1e7bfd588a1bd6fd781b20f6	sha256:c4566dffa7ee01bba425448827c06ec376ae32b5ff3db06f613475ecb85d981b	false	71646160
	ghcr.io/phanthienquoc/auth-service/web@sha256:14b10dd6f19452683e56b836e5d591fd34fc6281b9d542ee54b93e96c0455817	sha256:87ac2bcad17382a85ba196cba713fed99284e23e60aa9ce2fec5c3da4cfb754d	false	74077935
	ghcr.io/phanthienquoc/microfe-shell@sha256:ae64acc032ce13d046ab78c9628b5b0b308f812b67ddfab7503d91e5a3ed8dcd	sha256:d6d34a138c9fb485abe5e70cf0b084e2d8cf482474be71ba0397819b2697f059	false	25830437
	ghcr.io/phanthienquoc/microfe-ws@sha256:416bc16ade0becf398b0554571f6813985c55dffaf742042a7edef10ca2ea16d	sha256:a26e88e61c4420c79b2f23d6ca68b0b67880a3423cb773c48094ac77fc72aa99	false	65079739
	ghcr.io/phanthienquoc/tce-dashboard/service@sha256:132ce43d8fc109adee8473c27abea7f6952a3e6b31f0022b377ae99e920bd5b8	sha256:2d0aed1921c3ff6933374086497e8a10db7292777978a63ab49b646b4a29f7ff	false	380515098
	ghcr.io/phanthienquoc/tce-dashboard/web@sha256:21b42e9295ff9fc3393de4a22b8a957bbac8e5fe7e0fb1f44617c39643d48b2b	sha256:a8d5d0b3d08947d0222ab0737d0240e858bb3e33f4b16aa264e52b54e3d9df11	false	75598488
quay.io/jetstack/cert-manager-cainjector:v1.21.1	quay.io/jetstack/cert-manager-cainjector@sha256:ccf6b919ec0500745a47a910118f834f9636d0aac1ff221245cd2557ed8c7c98	sha256:187d7de7d1d04dd40dbc62236b0e75eea4a0ae336b0de824c6e27e28fb102381	false	11030656
quay.io/jetstack/cert-manager-controller:v1.21.1	quay.io/jetstack/cert-manager-controller@sha256:416a2d76870d996460e62bd7f521bf14fa017be9e3e904aab92163a331fcb61a	sha256:5283ffc3ebd6cf46ecf84f5e56730734b3de8d3de456c3a909f0077b5337c55d	false	22296047
quay.io/jetstack/cert-manager-webhook:v1.21.1	quay.io/jetstack/cert-manager-webhook@sha256:d8b3961b51c8c7320633f8208dc46bf88aa13804d0f7cbe48a096b2c523cee42	sha256:4694bc08f6c866b0820ff7e82d673029b6d48ba0aaf79af528987ca114f426ec	false	17710712

### GHCR image digest coverage
status: all cached GHCR-tagged images have RepoDigest
Containers in active platform namespaces (container ID, name, image reference, state):

### GitOps drift
Prepared checksum-verified cert-manager v1.21.1 manifest.
status: clean

### Active platform workload images, services and ingress
-- namespace default --
NAME         TYPE        CLUSTER-IP   EXTERNAL-IP   PORT(S)   AGE
kubernetes   ClusterIP   10.43.0.1    <none>        443/TCP   133d
-- namespace kube-node-lease --
-- namespace kube-public --
-- namespace kube-system --
kube-system   coredns                  rancher/mirrored-coredns-coredns:1.14.6
kube-system   local-path-provisioner   rancher/local-path-provisioner:v0.0.36
kube-system   metrics-server           rancher/mirrored-metrics-server:v0.9.0
kube-system   traefik                  rancher/mirrored-library-traefik:3.7.8
NAME             TYPE           CLUSTER-IP      EXTERNAL-IP   PORT(S)                      AGE
kube-dns         ClusterIP      10.43.0.10      <none>        53/UDP,53/TCP,9153/TCP       133d
metrics-server   ClusterIP      10.43.120.41    <none>        443/TCP                      133d
traefik          LoadBalancer   10.43.213.239   10.0.0.120    80:30225/TCP,443:30415/TCP   133d
-- namespace cert-manager --
cert-manager   cert-manager              quay.io/jetstack/cert-manager-controller:v1.21.1
cert-manager   cert-manager-cainjector   quay.io/jetstack/cert-manager-cainjector:v1.21.1
cert-manager   cert-manager-webhook      quay.io/jetstack/cert-manager-webhook:v1.21.1
NAME                      TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)            AGE
cert-manager              ClusterIP   10.43.138.27    <none>        9402/TCP           129d
cert-manager-cainjector   ClusterIP   10.43.135.132   <none>        9402/TCP           129d
cert-manager-webhook      ClusterIP   10.43.52.112    <none>        443/TCP,9402/TCP   129d
-- namespace microfe-platform --
microfe-platform   keycloak           quay.io/keycloak/keycloak:26.8.1
microfe-platform   microfe-auth       ghcr.io/phanthienquoc/auth-service/auth@sha256:81645012137c98333e7bfd3db8124f5320f81bea1e7bfd588a1bd6fd781b20f6
microfe-platform   microfe-auth-web   ghcr.io/phanthienquoc/auth-service/web@sha256:14b10dd6f19452683e56b836e5d591fd34fc6281b9d542ee54b93e96c0455817
microfe-platform   microfe-shell      ghcr.io/phanthienquoc/microfe-shell@sha256:ae64acc032ce13d046ab78c9628b5b0b308f812b67ddfab7503d91e5a3ed8dcd
microfe-platform   microfe-ws         ghcr.io/phanthienquoc/microfe-ws@sha256:416bc16ade0becf398b0554571f6813985c55dffaf742042a7edef10ca2ea16d
microfe-platform   mrcute-intro       nginxinc/nginx-unprivileged:1.27-alpine
microfe-platform   nats               nats:2.12-alpine
NAME               TYPE        CLUSTER-IP     EXTERNAL-IP   PORT(S)             AGE
keycloak           ClusterIP   10.43.142.95   <none>        80/TCP,9000/TCP     77d
microfe-auth       ClusterIP   10.43.83.168   <none>        80/TCP              88d
microfe-auth-web   ClusterIP   10.43.63.72    <none>        3000/TCP            31d
microfe-shell      ClusterIP   10.43.6.23     <none>        80/TCP              88d
microfe-ws         ClusterIP   10.43.86.34    <none>        8080/TCP            88d
mrcute-intro       ClusterIP   10.43.38.34    <none>        80/TCP              36d
nats               ClusterIP   10.43.147.69   <none>        4222/TCP,8222/TCP   85d
NAME                               CLASS     HOSTS                                                ADDRESS      PORTS     AGE
keycloak-public                    traefik   sso.mrcute.space                                     10.0.0.120   80, 443   77d
keycloak-registration-rate-limit   traefik   sso.mrcute.space                                     10.0.0.120   80, 443   66d
microfe-public                     traefik   app.mrcute.space,auth.mrcute.space,ws.mrcute.space   10.0.0.120   80, 443   88d
mrcute-root                        traefik   mrcute.space                                         10.0.0.120   80, 443   36d
-- namespace tce-prod --
tce-prod   tce-frontend   ghcr.io/phanthienquoc/tce-dashboard/web@sha256:21b42e9295ff9fc3393de4a22b8a957bbac8e5fe7e0fb1f44617c39643d48b2b
tce-prod   tce-service    ghcr.io/phanthienquoc/tce-dashboard/service@sha256:132ce43d8fc109adee8473c27abea7f6952a3e6b31f0022b377ae99e920bd5b8
NAME           TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)    AGE
tce-frontend   ClusterIP   10.43.99.130    <none>        80/TCP     129d
tce-service    ClusterIP   10.43.189.227   <none>        8210/TCP   129d
NAME   CLASS     HOSTS              ADDRESS      PORTS     AGE
tce    traefik   tce.mrcute.space   10.0.0.120   80, 443   129d
-- namespace k3s-debug --

## K3s service
active
enabled

### K3s recent warnings (last 2h)

## Keycloak diagnostics
NAME       READY   UP-TO-DATE   AVAILABLE   AGE   CONTAINERS   IMAGES                             SELECTOR
keycloak   0/0     0            0           77d   keycloak     quay.io/keycloak/keycloak:26.8.1   app.kubernetes.io/name=keycloak
Keycloak logs skipped: deployment is intentionally scaled to zero.

### Public OIDC probes (status and latency only)
https://sso.mrcute.space/realms/master/.well-known/openid-configuration http_code=503 time_total=0.082974s remote_ip=132.226.175.206
https://sso.mrcute.space/realms/mrcute/.well-known/openid-configuration http_code=503 time_total=0.047579s remote_ip=132.226.175.206
