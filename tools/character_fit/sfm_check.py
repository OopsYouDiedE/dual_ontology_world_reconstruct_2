"""Real SIFT / matching / incremental SfM on the unaltered illustration panels.

Only temporary files are written. The PNGs in the study directory are read once.
A sparse model with only two views is not a usable multiview reconstruction.
"""
import json
from pathlib import Path
import tempfile

import numpy as np
from PIL import Image
import pycolmap as cm

from views import PLATES

ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'docs/design/character_fit/studies'
WORK=ROOT/'artifacts/figure_fit'


def tiles(key,study):
    # All cameras in one sheet have exactly the same raster dimensions.
    step,down,count=(512,512,6) if study=='six' else (459,856,4)
    with Image.open(SRC/f'{key}_{study}.png') as sheet:
        for i in range(count):
            x=(i%3 if count==6 else i)*step
            y=(i//3 if count==6 else 0)*down
            yield sheet.crop((x,y,x+step,y+down)).convert('RGB')


def reconstruct(frames,relaxed=False):
    with tempfile.TemporaryDirectory(dir=WORK) as folder:
        path=Path(folder)
        db=path/'correspondence.db'
        inp=path/'source'
        inp.mkdir()
        for i,frame in enumerate(frames):
            frame.save(inp/f'{i:03}.png')
        reader=cm.ImageReaderOptions()
        reader.camera_model='SIMPLE_PINHOLE'
        extraction=cm.FeatureExtractionOptions()
        extraction.num_threads=4
        matching=cm.FeatureMatchingOptions()
        matching.num_threads=3
        verification=cm.TwoViewGeometryOptions()
        verification.ransac.random_seed=473
        if relaxed:
            extraction.sift.peak_threshold=.004
            matching.sift.max_ratio=.86
            matching.guided_matching=True
            verification.min_num_inliers=10
        cm.extract_features(db,inp,reader_options=reader,camera_mode=cm.CameraMode.SINGLE,
                extraction_options=extraction,device=cm.Device.cpu)
        cm.match_exhaustive(db,matching_options=matching,
                verification_options=verification,device=cm.Device.cpu)
        with cm.Database.open(db) as connection:
            out={name:int(getattr(connection,'num_'+name)()) for name in
                ('images','keypoints','matches','inlier_matches','verified_image_pairs')}
        outdir=path/'sparse'
        outdir.mkdir()
        opt=cm.IncrementalPipelineOptions()
        opt.random_seed=473
        opt.num_threads=4
        opt.min_model_size=3
        if relaxed:
            opt.min_num_matches=10
            opt.mapper.init_min_num_inliers=20
            opt.mapper.abs_pose_min_num_inliers=12
        solutions=cm.incremental_mapping(db,inp,outdir,options=opt)
        best=max(solutions.values(),key=lambda m:m.num_reg_images(),default=None)
        out.update(registered=0 if best is None else int(best.num_reg_images()),
                   tracks=0 if best is None else int(best.num_points3D()))
        return out


if __name__=='__main__':
    cm.logging.minloglevel=cm.logging.ERROR
    WORK.mkdir(exist_ok=True,parents=True)
    result={'version':cm.__version__}
    for study in ['six','pose']:
        for key in PLATES:
            tag=key+'_'+study
            result[tag]={}
            for relaxed in (False,True):
                label='relaxed' if relaxed else 'standard'
                trial=reconstruct(tiles(key,study),relaxed)
                result[tag][label]=trial
                print(tag,label,trial)
    (WORK/'sfm.json').write_text(json.dumps(result,indent=2),'utf8')
