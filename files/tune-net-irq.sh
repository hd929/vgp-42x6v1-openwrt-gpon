#!/bin/sh
for irq in $(grep -E "airoha_eth|airoha-pdma" /proc/interrupts | awk -F: '{print $1}' | tr -d ' '); do
  echo 1 > /proc/irq/$irq/smp_affinity 2>/dev/null || true
done
for irq in $(grep -E "mt7915e" /proc/interrupts | awk -F: '{print $1}' | tr -d ' '); do
  echo 2 > /proc/irq/$irq/smp_affinity 2>/dev/null || true
done
for q in /sys/class/net/eth0/queues/rx-* /sys/class/net/pon0/queues/rx-*; do
  [ -f "$q/rps_cpus" ] && echo 2 > "$q/rps_cpus" 2>/dev/null || true
  [ -f "$q/rps_flow_cnt" ] && echo 256 > "$q/rps_flow_cnt" 2>/dev/null || true
done
for q in /sys/class/net/phy*-ap*/queues/rx-* /sys/class/net/wlan*/queues/rx-*; do
  [ -f "$q/rps_cpus" ] && echo 1 > "$q/rps_cpus" 2>/dev/null || true
  [ -f "$q/rps_flow_cnt" ] && echo 4096 > "$q/rps_flow_cnt" 2>/dev/null || true
done
