# Changelog

## [0.1.7](https://github.com/krissen/bibber/compare/v0.1.6...v0.1.7) (2026-12-22)


### Features

* **open:** open the file linked to an entry ([#52](https://github.com/krissen/bibber/issues/52)) ([e02dd56](https://github.com/krissen/bibber/commit/e02dd56488006da4ead9c1a4fd4bfdeb822d2b46))

## [0.1.6](https://github.com/krissen/bibber/compare/v0.1.5...v0.1.6) (2026-12-22)


### Features

* **apa:** print conference, software version and record number ([#48](https://github.com/krissen/bibber/issues/48)) ([a90cbdb](https://github.com/krissen/bibber/commit/a90cbdba17c09d91ded5005621807c50dfdf420a))
* **apa:** print US statutes with their code and year ([#51](https://github.com/krissen/bibber/issues/51)) ([c12f3cd](https://github.com/krissen/bibber/commit/c12f3cd9d5397e1584a5a7b4cd16a70dd8f6a6c7))


### Bug Fixes

* **chicago:** drop a bare Released and keep conference capitals ([#50](https://github.com/krissen/bibber/issues/50)) ([088cf47](https://github.com/krissen/bibber/commit/088cf470e8583fc71eacae03f733b221ba31a9ba))

## [0.1.5](https://github.com/krissen/bibber/compare/v0.1.4...v0.1.5) (2026-12-22)


### Features

* **apa:** print translators, editors of authored works and the original year ([#46](https://github.com/krissen/bibber/issues/46)) ([0bb363f](https://github.com/krissen/bibber/commit/0bb363fc03c72b0c5cfb23eca4f389d170bbdc8c))
* **style:** add --style chicago for author-date reference lists ([#43](https://github.com/krissen/bibber/issues/43)) ([272f248](https://github.com/krissen/bibber/commit/272f2486579fa821df37353cc866c10b1e825cf4))


### Bug Fixes

* **apa:** never print notes in a reference ([#47](https://github.com/krissen/bibber/issues/47)) ([7fab52a](https://github.com/krissen/bibber/commit/7fab52a968a64bb1cbdc6d24479f1c87eb7f0e72))
* **apa:** render whole works and whole journal issues in full ([#45](https://github.com/krissen/bibber/issues/45)) ([1a05250](https://github.com/krissen/bibber/commit/1a052501318b6171c4fda0d2db45da7986c0e445))

## [0.1.4](https://github.com/krissen/bibber/compare/v0.1.3...v0.1.4) (2026-12-14)


### Features

* **interactive:** copy the citekey of a hit ([#41](https://github.com/krissen/bibber/issues/41)) ([4afc1e5](https://github.com/krissen/bibber/commit/4afc1e585b8ba5b6888fc0828d7c2228a891c0f4))
* **lint:** warn about suspicious names in --lint mode ([#36](https://github.com/krissen/bibber/issues/36)) ([6138b54](https://github.com/krissen/bibber/commit/6138b54e32c51ec0fe256cbc00f3ea2b3c5a867b)), refs [#33](https://github.com/krissen/bibber/issues/33)
* **search:** build a reference list from several searches and show citekeys ([#40](https://github.com/krissen/bibber/issues/40)) ([99e3233](https://github.com/krissen/bibber/commit/99e32333a1d6863e240121679c14eeaa6c484cd2))


### Bug Fixes

* **apa:** add year suffixes for same-author same-year references ([#28](https://github.com/krissen/bibber/issues/28)) ([1b328bc](https://github.com/krissen/bibber/commit/1b328bc7c83b75ceb9e1e27098a55955f0c06d86)), refs [#30](https://github.com/krissen/bibber/issues/30)
* **apa:** invert names written as First Last ([#32](https://github.com/krissen/bibber/issues/32)) ([9550264](https://github.com/krissen/bibber/commit/95502646a10a5db9b1b3df5cba63f1b6429bc879)), refs [#29](https://github.com/krissen/bibber/issues/29)
* **apa:** print name suffixes and keep the author's capitalization ([#35](https://github.com/krissen/bibber/issues/35)) ([b162958](https://github.com/krissen/bibber/commit/b162958e6cafdd4403c6543b2856ed31912b1b9f)), refs [#34](https://github.com/krissen/bibber/issues/34)

## [0.1.3](https://github.com/krissen/bibber/compare/v0.1.2...v0.1.3) (2026-11-28)


### Bug Fixes

* **apa:** move the title into the author position when there is no author ([#18](https://github.com/krissen/bibber/issues/18)) ([2a3a462](https://github.com/krissen/bibber/commit/2a3a4623931d884b355459d9d3a4bfed2c90c810))
* **parse:** read field names case-insensitively ([#25](https://github.com/krissen/bibber/issues/25)) ([39f5435](https://github.com/krissen/bibber/commit/39f54351384681d2827777f4e76bd3c87ac013d5))

## [0.1.2](https://github.com/krissen/bibber/compare/v0.1.1...v0.1.2) (2026-11-28)


### Bug Fixes

* **cache:** hash and parse the same read of each bib file ([#14](https://github.com/krissen/bibber/issues/14)) ([ac7e959](https://github.com/krissen/bibber/commit/ac7e959c0545a5663e19692c29c13c088752d46a))
* **cache:** prune temp files left by an interrupted cache write ([#17](https://github.com/krissen/bibber/issues/17)) ([d8ab9dd](https://github.com/krissen/bibber/commit/d8ab9dd546dbb76440af67b51472a457aa6cf9de)), closes [#15](https://github.com/krissen/bibber/issues/15)
* **legislation:** strip the SFS number from the middle of a title ([#13](https://github.com/krissen/bibber/issues/13)) ([7158bac](https://github.com/krissen/bibber/commit/7158bac5edc26a3a97c2c69db75f545fb747a664))

## [0.1.1](https://github.com/krissen/bibber/compare/v0.1.0...v0.1.1) (2026-11-12)


### Bug Fixes

* **cli:** accept positionals split by options ([#9](https://github.com/krissen/bibber/issues/9)) ([17d5230](https://github.com/krissen/bibber/commit/17d5230c3f56bb0f577c3fd28c7330d2ce46f480)), closes [#3](https://github.com/krissen/bibber/issues/3)


### Documentation

* **comparison:** compare bibber with similar tools ([#12](https://github.com/krissen/bibber/issues/12)) ([47b0c40](https://github.com/krissen/bibber/commit/47b0c404d2df7ef899f4ddc7762e45bb818bd7e5))
* **readme:** say that the interactive lang command sets the default for later runs ([b5d54a5](https://github.com/krissen/bibber/commit/b5d54a52a1f6b68dbb9da1242356af88ab77ee8e))
