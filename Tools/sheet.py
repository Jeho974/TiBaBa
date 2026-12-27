import sys,glob
from PIL import Image
out=sys.argv[1]; fs=sys.argv[2:]; n=min(4,len(fs)) if len(fs)!=4 else 2
w=min(480,1600//n); im=[Image.open(f).convert('RGB').resize((w,w)) for f in fs]; r=-(-len(im)//n)
o=Image.new('RGB',(w*n,w*r))
for i,x in enumerate(im): o.paste(x,(w*(i%n),w*(i//n)))
o.save(out)
