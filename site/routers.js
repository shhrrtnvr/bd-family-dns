// Router guides. Menu names differ between models and firmware versions.
// "checked" = someone confirmed these steps on a real router, with
// screenshots. Unchecked guides still show, with a note.
window.ROUTERS = [
  {
    id: "tplink",
    name: "TP-Link",
    address: "tplinkwifi.net",
    altAddress: "192.168.0.1",
    checked: false,
    dns: [
      "নতুন ধরনের পাতায়: <strong>Advanced → Network → DHCP Server</strong>",
      "পুরনো নীল/সবুজ পাতায়: বাঁ দিকে <strong>DHCP → DHCP Settings</strong>",
    ],
    ipv6: "<strong>Advanced → IPv6</strong>-এ গিয়ে IPv6 বন্ধ (Off) করুন। এই ঘর না থাকলে কিছু করার দরকার নেই।",
  },
  {
    id: "tenda",
    name: "Tenda",
    address: "tendawifi.com",
    altAddress: "192.168.0.1",
    checked: false,
    dns: [
      "<strong>Internet Settings</strong>-এ DNS অংশে <strong>Manual</strong> বেছে নিন",
      "না পেলে: <strong>Advanced → LAN Settings / DHCP Server</strong>",
    ],
    ipv6: "<strong>Advanced → IPv6</strong> থাকলে সেটা বন্ধ করুন।",
  },
  {
    id: "mercusys",
    name: "Mercusys",
    address: "mwlogin.net",
    altAddress: "192.168.1.1",
    checked: false,
    dns: ["<strong>Advanced → Network → DHCP Server</strong>"],
    ipv6: "<strong>Advanced → Network → IPv6</strong> থাকলে সেটা বন্ধ করুন।",
  },
  {
    id: "xiaomi",
    name: "Xiaomi / Redmi (Mi Router)",
    address: "192.168.31.1",
    altAddress: "miwifi.com",
    checked: false,
    dns: ["<strong>Settings → Network settings</strong>, নিচে DNS অংশে <strong>Manual DNS</strong> চালু করুন"],
    ipv6: "<strong>Settings → Network settings → IPv6</strong> থাকলে সেটা বন্ধ করুন।",
  },
  {
    id: "netis",
    name: "Netis",
    address: "netis.cc",
    altAddress: "192.168.1.1",
    checked: false,
    dns: ["<strong>Advanced → Network → WAN</strong>, DNS অংশে <strong>Manual</strong> বেছে নিন"],
    ipv6: "<strong>Advanced → IPv6</strong> থাকলে সেটা বন্ধ করুন।",
  },
];
