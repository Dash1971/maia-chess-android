<a id="open-board-scanner"></a>

# Maia-3 model provenance

Mobile Maia bundles an ONNX conversion of the released Maia-3 79M model so
that all play and analysis can run offline.

## Upstream source

- Project: <https://github.com/CSSLab/maia3>
- Source revision: `1e13597c42d4858b7cfd7cfdae01e297263364b2`
- Checkpoint repository: <https://huggingface.co/UofTCSSLab/Maia3-79M>
- Checkpoint repository revision: `a107d6ceb7b298cb04ae1da4edffe2939858b894`
- Checkpoint file: `maia3-79m.pt`
- Checkpoint size: `315651851` bytes
- Checkpoint SHA-256:
  `3fc6181d5db789b45a15305732148757ae74efa3e0028e81ba335b462dac45c2`
- License: GNU Affero General Public License v3.0

The model card identifies the file as the released Maia3-79M checkpoint and
applies the AGPL-3.0 license to the model repository. The Maia-3 source
repository is licensed under the same license.

## Bundled conversion

- File: `assets/models/maia3-79m.onnx`
- Size: `316034244` bytes
- SHA-256:
  `3454b03ae78baa64a87b345fdb1a457265d912caec531039b074f07eda0d8010`
- ONNX producer: PyTorch `2.2.2`
- ONNX IR version: `8`
- ONNX opset: `17`

The ONNX file is a converted form of the upstream checkpoint. It does not add
training data or change the learned weights. It remains covered by Maia-3's
AGPL-3.0 license.

## Reproduction

Create an isolated Python 3.12 environment, install the pinned packages in
`tool/requirements-maia3-onnx.txt`, and install the pinned Maia-3 source:

```sh
python3.12 -m venv .venv-maia-export
. .venv-maia-export/bin/activate
python -m pip install -r tool/requirements-maia3-onnx.txt
python -m pip install \
  "git+https://github.com/CSSLab/maia3.git@1e13597c42d4858b7cfd7cfdae01e297263364b2"
```

Download `maia3-79m.pt` from the pinned checkpoint revision and verify its
SHA-256 digest before placing it in the Hugging Face cache used by Maia-3. Then
run:

```sh
python tool/export_maia3_onnx.py \
  --model maia3-79m \
  --output assets/models/maia3-79m.onnx
shasum -a 256 assets/models/maia3-79m.onnx
```

The exporter loads the checkpoint locally, exports with opset 17, validates
the ONNX graph, and compares ONNX Runtime outputs with the PyTorch outputs. A
clean re-export from the revisions and package versions above produced a file
that was byte-for-byte identical to the bundled ONNX file.

## Stable 2.7 classifier and scanner

Stable 2.7 adds the pinned Open Brilly Finder Mute Exchange classifier ([source, hash and parity](docs/OPEN_BRILLY_FINDER_27.md)) and two Open Board Scanner ONNX models ([source, hashes and training disclosure](docs/BOARD_SCANNER_27.md#model-and-scope)). They do not replace the Maia 79M engine. The scanner was [accepted for Stable 2.7 on the disclosed basis](docs/decisions/2026-11-30-board-scanner-stable.md); this is not F-Droid adjudication or artifact qualification. Stable and Preview APKs retain only the existing 79M Maia model. The explicit Dev channel selects the existing 5M conversion; its source reference is shared without bundling it in Stable.

<a id="open-brilly-finder--preview-27-draft"></a>

## Open Brilly Finder — Preview 2.7

This is a separate move-classification model, not a replacement Maia engine.

- Project: [Open Brilly Finder](https://github.com/Dash1971/open-brilly-finder),
  revision `59cab58a8b63387d9775252f03a6875fe451f697`.
- Exact source: `studies/brilliant-exchange-2026-11-22/model/mute-exchange-model.json`.
- Bundled asset: `assets/classifiers/mute-exchange-model.json`, 480,186 bytes.
- SHA-256: `992a792a646b11e612486c4fe26796fc38ee47f395f2220b00d26db65ba1e27d`.
- 91 named features; 222 exported trees; cutoff `0.8193002847777424`.
  The upstream description's 400 trees is the training iteration cap, not the
  actual exported tree count. The asset is unchanged.
- License: AGPL-3.0-only, under the pinned project's LICENSE and source boundaries.

Runtime loading checks the asset's byte count and SHA-256. Dart inference is
checked against all 360 upstream parity fixtures. See the
[integration contract](docs/OPEN_BRILLY_FINDER_27.md) and
[third-party notices](THIRD_PARTY_NOTICES.md). No training stack, engine binary,
Node package or research corpus is added to the application bundle.

## Dev 5M channel

The canonical source also retains the existing red-icon Dev model as a pinned
Git LFS reference. It is selected only by the explicit Dev builder; the committed
Stable asset declaration and the unflavored F-Droid build still select 79M.

- Maia-3 source revision: `1e13597c42d4858b7cfd7cfdae01e297263364b2`.
- Checkpoint: [UofTCSSLab/Maia3-5M](https://huggingface.co/UofTCSSLab/Maia3-5M/tree/b6559de2398d7140b985f28fd2c19fb5e47ddabe), revision `b6559de2398d7140b985f28fd2c19fb5e47ddabe`.
- `maia3-5m.pt`: 20,968,049 bytes, SHA-256 `ba14208b2992d85502f5fb501934abf6aaaeb355e9f3fdf90e326911f562524f`.
- Existing ONNX conversion: `assets/models/maia3-5m.onnx`, 21,346,652 bytes, SHA-256 `ddae2aa893b5ca7ec94d24178871f1c337d09fd72ff38abe8d76b8ecf08cb942`.
- Code/weights retain Maia-3's AGPL-3.0 license; the checkpoint card's CC-BY-4.0 reference is for the paper. See [notices](THIRD_PARTY_NOTICES.md#maia-3-dev-5m-conversion).

These references are carried from the retained Preview provenance, not a new
export or numerical qualification. The native build guard and channel APK
verifier check the selected bytes/hash and reject an extra bundled model.
See [channel builds](docs/CHANNEL_BUILDS.md) for the deterministic Dev asset
selection and its restoration after the build.
