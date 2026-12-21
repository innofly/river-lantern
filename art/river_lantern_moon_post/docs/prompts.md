# 달빛 테마의 첫 편지 제작 자료

내장 이미지 생성 도구로 집, 빈 편지지, 접은 별, 창호지 조명 원화를 투명 배경으로 제작했다. 참조 파일은 기존 에셋 팩의 `assets/images/river_lantern/moonlight/` 기준이다. 집 두 상태 모두 같은 원화로 Flutter에서 렌더링했다. 켜진 상태는 창호지와 원작의 `drawGlow`, 접은 별을 창문에 얹었다.

## 집

참조 파일 `reeds.png`, `boat.png` · `transparent_background=true`

```text
Use case: stylized-concept. Make ONE charming game sprite, isolated on true transparent alpha, a little Korean riverside cottage at night with its window DARK, for our mobile watercolor game. Image 1 = reference for moonlit reeds, image 2 = watercolor paint handling and paper grain reference only. Beautiful handpainted Korean storybook watercolor and opaque gouache on textured paper, confident economy of shape, delicate granulated blue pigment. Compact, cozy and evocative silhouette that reads even as a 70px sprite. Straight on FRONT ELEVATION facing the viewer, centered and level, no perspective, full view of the entire house. Near-square canvas, single cottage fills about 88% of width, leave safe transparent margins on every side. 
One small, humble, one-room hanok with a beautifully pitched curved slate indigo giwa tile roof, gracefully upturned corner tips with moonlit silver-blue rims, simple exposed chestnut wood rafters and frame, cool muted blue-grey plaster, few irregular river stones at the foundation, tiny tufts of muted blue-green reeds with a few silvery seed heads at its two lower edges like image 1. Distinct gently lit silhouette against a navy river when used. Hero feature: ONE oversized perfectly CIRCULAR front-facing window in exact middle of facade, a symmetrical round brown wooden rim around a completely empty solid dark midnight-blue paper pane. Big window diameter about one third of house width. A decorative very narrow concentric wooden outline around the rim, clean empty uninterrupted deep indigo circular center with subtle paper texture. The center MUST remain a very dark closed opaque disc, no bars, no mullions or decorations crossing the disc, nothing inside. All lights out. No other windows, no doors on this facade. Moonlight glances on the roof from above-left. NO warm illumination, NO stars, NO hanging lanterns, no candle, no house glow, no boats, no characters, no landscape, no ground shadow, no water, no sky, no moon, no frame, no lettering or marks, no drop shadow or sticker outline. All exterior background must be true clear alpha without a painted checkerboard.
```

## 편지지

참조 파일 `reeds.png`, `boat.png`, `lotus.png` · `transparent_background=true`

```text
Use case: stylized-concept. Create a premium usable UI stationery sprite for our Korean watercolor game. ONE SINGLE UNWRITTEN, unfolded open sheet of warm ivory Korean hanji letter paper seen directly from overhead. PORTRAIT 4:5 shape with width almost as large as height, flat and perfectly axis aligned, centered. Full-bleed even rectangle with naturally slightly deckled handmade edges and a tiny turned-up paper fold at its upper right corner. Keep 4% true transparent padding all around. OPAQUE warm pale cream center, barely visible fibers, soft little amber touches to the extreme edges, no burnt or ruined look. Beautifully art-directed with restraint, delicate, whimsical, quiet. This image will receive live Korean body text printed later by a game, leave the inner 80% of width and upper 78% of height absolutely EMPTY, uniformly light ivory and easy to read. Absolutely NO text, NO lines for writing, no letters, no marks, no watermark, no seal, no envelope, no surrounding objects, no rectangular stroke border.
References 1 and 3 are the in-game moonlit reeds and lotus watercolor specimens. Reference 2 is the little folded sailboat in our story. Paint a sparse, beautiful miniature watercolor illustration ONLY along the very bottom 13% of the page. Tiny authentic folded origami paper boat with a single little candle from image 2 floats on a strip of soft, muted indigo watercolor river, luminous gold reflection just below, muted green wisps of reeds at the lower left and a tiny pale pink lotus at lower right. The illustration at the foot should fade gracefully upwards into the smooth ivory paper. Top edge has the folded corner and otherwise nothing. NOT a photoreal mockup, no environment, no hand, no vignette. Entire sheet in view, clean edge on true transparent background, no checkerboard pattern.
```

## 별 장식

참조 파일 `boat.png`, `lantern.png` · `transparent_background=true`

```text
Use case: stylized-concept. Create the SINGLE small golden star that a child has made for a Korean riverside window. The entire transparent PNG is one beautiful bright FIVE-POINTED Korean folded hanji paper star ornament for a watercolor mobile game. Reference 1 is our folded paper boat for handmade watercolor texture and structure of folds. Reference 2 is only a color and warm translucence reference for gold candlelight. This is a new star. Elegant clean iconic star silhouette, exactly FIVE balanced tips and five inner corners, one tip points STRAIGHT UP. Facing viewer perfectly flat on, symmetrically centered on a square canvas, fills 84% of canvas, generous clear margin on all sides. Chunky enough to read as a perfect classic five-point star at 12px. Subtly softened paper tips, sharp inner valleys. Each ray has a single delicate raised fold ridge pointing from the luminous center up to its tip. Layered warm lemon-gold, light honey and apricot-orange facet shading, rich golden contour, pearly pale highlights, finely granulated handmade paper fibers and controlled watercolor pooling at creases. Make it appear illuminated from inside, clear golden edge, a warm bright center, beautiful tactile craftsmanship. No words, no eyes or face, no jewel, no extra lights, no glitter particles, no halo or exterior bloom, no other stars, NO string, NO wire, NO hook, NO hanging loop, no ribbon or tassel, no background, no white outline, no ground or cast shadow, no scene, no boat and no lantern. Transparent PNG with true alpha all around the star.
```

## 창호지 조명

`transparent_background=true`

```text
Use case: stylized-concept. Draw ONE game lighting sprite, a luminous CIRCULAR paper pane, as a transparent standalone layer for a Korean hanok window at night. Perfectly flat facing the viewer, an exactly round even disc of hand-painted TRANSLUCENT BACKLIT MULBERRY PAPER only, warm persimmon amber and vermilion fading into deep rich sienna red at the very outer rim. Its subtle honey-copper radial illumination and paper fibers should suggest candlelight behind rice paper. Reserve darker, saturated warm russet colors, so that a bright yellow star will read clearly when we later place it over this lit pane in the game. Delicate fine mottled watercolor texture and fine handmade hanji fibers inside the disc, faint atmospheric variations of warm flame light softly falling off towards its outer edge. No white center. No star, no window frame, no lines, no rim decoration, no icon, no cutouts, no symbols, no type, no gradients outside its edge, no fire, no flames or highlights, no glossy gloss, no backdrop. Strictly a flat 2D CIRCLE OF GLOWING DEEP AMBER PAPER only, its softest light in the center. Square canvas, flat perfectly circular disc centered with about 6% clear padding all around, opaque across the whole interior with the entire area outside the circular pane perfectly transparent alpha.
```
