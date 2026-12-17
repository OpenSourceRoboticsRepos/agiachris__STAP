# STAP: Sequencing Task-Agnostic Policies (ICRA 2023) - replication image.
#
# Python 3.8 + PyTorch 1.12.1 (CUDA 11.6 wheels, sm_86 OK) + PyBullet, with the
# versions pinned in Pipfile.lock. The submodule third_party/scod-regression must be
# checked out (git clone --recurse-submodules).
#
# Build:
#   docker build -t osrr/agiachris__stap:demo .
# Smoke demo (no downloads; random skills, one planning episode, CPU or GPU):
#   docker run --rm --gpus all osrr/agiachris__stap:demo
# Planning evaluation with the released checkpoints (see docker/README_demo.md):
#   docker run --rm --gpus all -v <models>:/opt/stap/models \
#     -v <out>:/out -e STAP_OUT=/out osrr/agiachris__stap:demo \
#     bash docker/eval_checkpoints.sh
FROM python:3.8-bookworm

ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1 PYTHONUNBUFFERED=1
RUN apt-get update && apt-get install -y --no-install-recommends \
        cmake build-essential git swig libgl1 libglib2.0-0 unzip \
    && rm -rf /var/lib/apt/lists/*

RUN pip install --upgrade "pip<24" "setuptools==68.0.0" wheel \
    && pip install torch==1.12.1+cu116 torchvision==0.13.1+cu116 torchaudio==0.12.1 \
        --extra-index-url https://download.pytorch.org/whl/cu116
RUN pip install functorch==0.2.1 numpy==1.24.3 scipy==1.10.1 gym==0.26.2 \
        pybullet==3.2.5 box2d-py==2.3.8 ctrlutils==1.4.1 spatialdyn==1.4.4 \
        imageio==2.31.1 pillow==9.5.0 scikit-image==0.21.0 pyyaml==6.0 \
        tensorboard==2.13.0 tqdm==4.65.0 matplotlib==3.7.1 pandas==2.0.2 \
        seaborn==0.12.2 shapely==2.0.1 tyro==0.5.3 opencv-python-headless==4.7.0.72 \
        atomicwrites==1.4.1 pexpect==4.8.0 redis==4.5.5 gdown==4.7.1 \
        python-dateutil==2.8.2
# pysymbolic (fork pinned in Pipfile.lock) does not build as is: its setup.py imports
# setuptools.extern (gone from recent setuptools, so build without isolation against the
# pinned setuptools 68), and its old pybind11 compiles the module with -std=c++14 while
# the headers need C++17 (std::optional, CTAD). Pass C++17 to CMake.
RUN git clone https://github.com/kevin-thankyou-lin/symbolic /tmp/symbolic \
    && cd /tmp/symbolic && git checkout 0b2d558aeb4be20066f1ac0d3b3b6982a22c14b0 \
    && git submodule update --init --recursive \
    && sed -i 's|"-DBUILD_PYTHON=ON",|"-DBUILD_PYTHON=ON", "-DPYBIND11_CPP_STANDARD=-std=c++17", "-DCMAKE_CXX_STANDARD=17",|' setup.py \
    && grep -q PYBIND11_CPP_STANDARD setup.py \
    && pip install --no-build-isolation . && cd / && rm -rf /tmp/symbolic \
    && python -c "import symbolic"

WORKDIR /opt/stap
COPY . /opt/stap
RUN pip install --no-deps -e third_party/scod-regression && pip install --no-deps -e . \
    && useradd -m -u 1000 stap && chown -R stap:stap /opt/stap

USER stap
CMD ["bash", "docker/run_demo.sh"]
