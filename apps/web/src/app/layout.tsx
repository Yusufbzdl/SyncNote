import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "SyncNote Studio — Senkronize Video, PDF ve Akıllı Ders Notu Platformu",
  description:
    "Video dersler ve PDF dokümanları üzerinde zaman damgalı ve sayfa referanslı notlar alın, tek tıkla estetik PDF çıktısına dönüştürün.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="tr" suppressHydrationWarning>
      <body className="antialiased selection:bg-indigo-500/20 selection:text-indigo-600">
        {children}
      </body>
    </html>
  );
}
