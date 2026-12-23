import type { Metadata, Viewport } from "next";
import "./globals.css";
import './demo.css';
import './admin.css';
import { Providers } from "../providers/query";
export const metadata: Metadata = {
  title: "Pickus Admin",
  description: "Pickus operations administration",
};
export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};
export default function Layout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <body>
        <Providers>{children}</Providers>
      </body>
    </html>
  );
}
