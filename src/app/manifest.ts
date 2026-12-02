import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Awaken Sleep Journal",
    short_name: "Awaken",
    description: "A personal journal for sleep balance and daily energy.",
    start_url: "/",
    scope: "/",
    display: "standalone",
    background_color: "#0c1022",
    theme_color: "#0c1022",
    icons: [
      { src: "/awaken-192.png", sizes: "192x192", type: "image/png" },
      { src: "/awaken-512.png", sizes: "512x512", type: "image/png" },
    ],
  };
}
