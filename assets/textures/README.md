# Optional textures

The station draws its own wall, floor and ceiling textures in code, so the game needs nothing here.
To use real images instead, put them in this folder with these names (any one of .jpg, .png, .webp):

| File | Used for |
|---|---|
| `wall` | corridor and room walls |
| `floor` | the floor |
| `ceiling` | the ceiling |

A missing file just keeps the drawn texture for that surface.

## Where to get free textures

Use only images that are free to reuse (CC0 / public domain). Two good sources:

- Poly Haven: https://polyhaven.com/textures (all CC0)
- ambientCG: https://ambientcg.com (all CC0)

Download the **colour / albedo** image (1K is enough), rename it to `wall`, `floor` or `ceiling`, and
drop it here. Pick tileable ones, such as metal panels, plates or concrete. A mid-grey image works best
because the station tints it with its colour theme.

## Record the source

For every image you add, write a line in `LICENSES.md` (name, author, source link, licence).
