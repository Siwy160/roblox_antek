// Draws one building from a parts dump (tools/dump-parts.luau) in four diagonal views.
// URL params: parts (json url), b (building id), interior (0|1).
import * as THREE from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

const q = new URLSearchParams(location.search);
const building = q.get("b");
const interior = q.get("interior") === "1";
const W = 1280, H = 800;

const records = (await (await fetch(q.get("parts"))).json()).filter((r) => r.b === building && r.t !== 1);

function matrix(cf) {
	const [x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22] = cf;
	return new THREE.Matrix4().set(r00, r01, r02, x, r10, r11, r12, y, r20, r21, r22, z, 0, 0, 0, 1);
}

// Lowest world y of a record's oriented box.
function lowest(r) {
	const [, y, , , , , r10, r11, r12] = r.cf;
	return y - (Math.abs(r10) * r.s[0] + Math.abs(r11) * r.s[1] + Math.abs(r12) * r.s[2]) / 2;
}

// Roblox WedgePart: back face (+Z) full height, slope falls to 0 at the front (-Z), bottom full.
function wedgeGeometry(sx, sy, sz) {
	const x = sx / 2, y = sy / 2, z = sz / 2;
	const A = [-x, -y, -z], B = [x, -y, -z], C = [x, -y, z], D = [-x, -y, z], E = [-x, y, z], F = [x, y, z];
	const tris = [
		[A, C, B], [A, D, C], // bottom
		[D, F, C], [D, E, F], // back
		[A, B, F], [A, F, E], // slope
		[A, E, D], // left side
		[B, C, F], // right side
	];
	const pos = [];
	for (const t of tris) for (const v of t) pos.push(...v);
	const g = new THREE.BufferGeometry();
	g.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3));
	g.computeVertexNormals();
	return g;
}

const loader = new GLTFLoader();
const kitCache = {};
function loadKit(kit) {
	kitCache[kit] ??= new Promise((res) => loader.load(`/assets/kit/${kit}.glb`, (g) => res(g.scene), undefined, () => res(null)));
	return kitCache[kit];
}

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x9bb7d4);
scene.add(new THREE.AmbientLight(0xffffff, 0.9));
const sun = new THREE.DirectionalLight(0xffffff, 2.2);
sun.position.set(-60, 120, 40);
scene.add(sun);

const shown = interior ? records.filter((r) => lowest(r) <= 11) : records;
const box = new THREE.Box3();
const magenta = new THREE.MeshLambertMaterial({ color: 0xff00ff });

for (const r of shown) {
	let obj;
	const color = new THREE.Color(r.col[0], r.col[1], r.col[2]);
	if (r.kit && r.piece) {
		const kitScene = await loadKit(r.kit);
		const src = kitScene && kitScene.getObjectByName(r.piece);
		if (src) {
			obj = src.clone(true);
			obj.position.set(0, 0, 0);
			obj.rotation.set(0, 0, 0);
			obj.scale.set(1, 1, 1);
			obj.updateMatrixWorld(true);
			const bb = new THREE.Box3().setFromObject(obj);
			const size = bb.getSize(new THREE.Vector3());
			const centre = bb.getCenter(new THREE.Vector3());
			const inner = new THREE.Group();
			inner.add(obj);
			obj.position.sub(centre);
			inner.scale.set(r.s[0] / (size.x || 1), r.s[1] / (size.y || 1), r.s[2] / (size.z || 1));
			obj = inner;
		}
	}
	if (!obj) {
		const geo = r.c === "WedgePart" ? wedgeGeometry(...r.s) : new THREE.BoxGeometry(...r.s);
		obj = new THREE.Mesh(geo, r.kit ? magenta : new THREE.MeshLambertMaterial({ color }));
	}
	const holder = new THREE.Group();
	holder.add(obj);
	holder.matrixAutoUpdate = false;
	holder.matrix.copy(matrix(r.cf));
	scene.add(holder);
	holder.updateMatrixWorld(true);
	box.expandByObject(holder);
}

const centre = box.getCenter(new THREE.Vector3());
const radius = box.getSize(new THREE.Vector3()).length() / 2;
const ground = new THREE.Mesh(new THREE.PlaneGeometry(radius * 8, radius * 8), new THREE.MeshLambertMaterial({ color: 0x808080 }));
ground.rotation.x = -Math.PI / 2;
ground.position.set(centre.x, box.min.y - 0.02, centre.z);
scene.add(ground);

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setSize(W, H);
renderer.setScissorTest(true);
document.body.appendChild(renderer.domElement);

const pitch = THREE.MathUtils.degToRad(interior ? 60 : 30);
// NE, NW, SE, SW: azimuths about +Y (Roblox +X east, -Z north).
const views = [[1, -1], [-1, -1], [1, 1], [-1, 1]];
const cw = W / 2, ch = H / 2;
views.forEach(([sx, sz], i) => {
	const cam = new THREE.PerspectiveCamera(35, cw / ch, 1, radius * 20);
	const d = (radius / Math.sin(THREE.MathUtils.degToRad(35 / 2))) * 1.05;
	const horiz = d * Math.cos(pitch);
	cam.position.set(centre.x + (sx * horiz) / Math.SQRT2, centre.y + d * Math.sin(pitch), centre.z + (sz * horiz) / Math.SQRT2);
	cam.lookAt(centre);
	const vx = (i % 2) * cw, vy = (1 - Math.floor(i / 2)) * ch;
	renderer.setViewport(vx, vy, cw, ch);
	renderer.setScissor(vx, vy, cw, ch);
	renderer.render(scene, cam);
});
window.__ready = shown.length;
