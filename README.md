# Space Shooter 2P

## Demo video

[Watch the multiplayer demo](video/20261213-1047-28.0106919.mp4)

A local and ENet-connected 2-player space shooter made with Godot 4. In local mode,
both players share one screen. Online sessions use port 2456: the host chooses
**Online → Host**, then the other player chooses **Online → Join** and enters the
host's LAN IPv4 address. Allow UDP traffic on port 2456 through the host firewall.

The host is authoritative for online gameplay. The client sends player movement and fire
input; the host simulates collisions, enemies, bullets, asteroid fields, lives, scores,
and waves, then sends serialized snapshots to the client. A match restarts on both
instances, and either side gets a disconnect screen when its peer leaves.

## Two-instance network check

1. Launch two game instances on the same machine, or launch one on each device on the
   same LAN. For a same-machine check, use `127.0.0.1` as the join address.
2. In the first instance, choose **Play → 2 Players → Online → Host**.
3. In the second, choose **Play → 2 Players → Online → Join**, enter the host IPv4
   address, and connect.
4. Move and shoot from both instances. Confirm player positions, enemy waves, lives,
   scores, asteroid fields, and game-over state match on both screens.
5. Close one instance during a match and confirm the other returns to the disconnected
   screen.

Online sessions use UDP port 2456. LAN play generally needs a firewall allowance on
the host; internet play may also require router port forwarding. This is a small
peer-hosted game session and does not include matchmaking, relay, or a backend.
