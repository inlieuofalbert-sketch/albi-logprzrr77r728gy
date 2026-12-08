# Goddot2 Sewer Glow

Open project.godot in Godot 4 and run the main scene. The top row is teal, amber, violet, and jade mushrooms. The bottom row is the four luminous moss patches.

The base art uses the original 50-degree view and keeps the source sprite positions and pixels. The six-second cosine cycle changes only the opacity of the matching emission and halo layers. Each plant has a small phase offset. No layer changes position, size, or shape.

Plants.png is the static atlas. Emission.png is a nearest-filtered pixel layer. Halo.png is a soft light texture with linear filtering. All regions are 256 by 192 pixels. Region origins are x = 64, 384, 704, or 1024 and y = 64 or 320. The included scene shows the layers at half the source asset scale for review. Choose the placement scale that matches your sewer scene. To integrate individual plants, reuse the matching cell from all three atlases and hold all three at the same position and pivot.
