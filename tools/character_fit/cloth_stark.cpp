#define SYMX_CODEGEN_DIR "codegen"
#define SYMX_COMPILER_PATH "AUTO"
// Same flat shirt and initial drape. Isolate material response with pinned seam samples.
#include <stark>
#include <fstream>
#include <iomanip>
int main(int argc,char** argv){
    const bool contact=argc>1;
    std::ifstream f("input.txt");
    int n,m,k;
    if(!(f>>n>>m>>k))return 1;
    std::vector<Eigen::Vector3d> rest(n),start(n);
    std::vector<std::array<int,3>> tri(m);
    std::vector<int> pins(k);
    for(auto& a: rest) f>>a[0]>>a[1]>>a[2];
    for(auto& a: start) f>>a[0]>>a[1]>>a[2];
    for(auto& a: tri) f>>a[0]>>a[1]>>a[2];
    for(auto& a: pins) f>>a;
    if(!f)return 2;
    symx::set_compiler_path("toolchain.bat");
    symx::suppress_compiler_output(false);
    stark::Settings s;
    if(contact)s.output.codegen_directory="bodycode";
    s.execution.n_threads=contact?5:2;
    s.output.simulation_name="detective";
    s.output.output_directory="results";
    s.simulation.init_frictional_contact=contact;
    s.simulation.max_time_step_size=.004;
    std::cerr<<"init"<<std::endl;
    stark::Simulation sim(s);
    std::cerr<<"model"<<std::endl;
    auto mat=stark::Surface::Params::Cotton_Fabric();
    if(contact)mat.contact.set_contact_thickness(.0003);
    auto h=sim.presets->deformables->add_surface("shirt",rest,tri,mat);
    for(int i=0;i<n;i++)h.point_set.set_position(i,start[i]);
    if(contact){
        int nv,nt,ns;
        if(!(f>>nv>>nt>>ns))return 3;
        std::vector<Eigen::Vector3d> v(nv);
        std::vector<std::array<int,3>> t(nt);
        std::vector<int> a(ns),b(ns);
        for(auto& x:v)f>>x[0]>>x[1]>>x[2];
        for(auto& x:t)f>>x[0]>>x[1]>>x[2];
        for(int j=0;j<ns;j++)f>>a[j]>>b[j];
        if(!f)return 4;
        auto mannequin=sim.rigidbodies->add(100.,Eigen::Matrix3d::Identity()*10.);
        sim.rigidbodies->add_constraint_fix(mannequin);
        auto skin=sim.interactions->contact->add_triangles(mannequin,v,t,stark::ContactParams().set_contact_thickness(.0003));
        h.contact.disable_collision(h.contact);
        skin.disable_collision(skin);
        h.contact.set_friction(skin,.1);
        sim.interactions->attachments->add(h.point_set,h.point_set,a,b,
            stark::EnergyAttachments::Params().set_stiffness(500.).set_tolerance(.01));
    }else{
    auto bc=stark::EnergyPrescribedPositions::Params();
    bc.set_stiffness(1e6);
    sim.deformables->prescribed_positions->add(h.point_set,pins,bc);
    }
    std::cerr<<"run"<<std::endl;
    sim.run(.048);
    std::ofstream o("result.txt");
    o<<std::setprecision(12)<<sim.get_time()<<"\n";
    for(int i=0;i<n;i++)o<<h.point_set.get_position(i).transpose()<<"\n";
}
