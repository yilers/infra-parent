import{A as e,B as t,D as n,Et as r,F as i,M as a,Ot as o,P,bt as c,k}from"./vue.runtime.esm-bundler-ETWtPR4v.js";import{C,w}from"./useConfigInject-BkH-jXtQ.js";P(),c();var f=Symbol(`iconContext`),p=function(){return i(f,{prefixCls:o(`anticon`),rootClassName:o(``),csp:o()})};function m(){return!!(typeof window<`u`&&window.document&&window.document.createElement)}var h=`data-vc-order`,g=`vc-icon-key`,_=new Map;function v(){var e=(arguments.length>0&&arguments[0]!==void 0?arguments[0]:{}).mark;return e?e.startsWith(`data-`)?e:`data-${e}`:g}function y(e){return e.attachTo?e.attachTo:document.querySelector(`head`)||document.body}function b(e){return Array.from((_.get(e)||e).children).filter(function(e){return e.tagName===`STYLE`})}function x(e){var t=arguments.length>1&&arguments[1]!==void 0?arguments[1]:{};if(!m())return null;var n=t.csp,r=t.prepend,i=document.createElement(`style`);i.setAttribute(h,function(e){return e===`queue`?`prependQueue`:e?`prepend`:`append`}(r)),n&&n.nonce&&(i.nonce=n.nonce),i.innerHTML=e;var a=y(t),o=a.firstChild;if(r){if(r===`queue`){var P=b(a).filter(function(e){return[`prepend`,`prependQueue`].includes(e.getAttribute(h))});if(P.length)return a.insertBefore(i,P[P.length-1].nextSibling),i}a.insertBefore(i,o)}else a.appendChild(i);return i}P();function S(e){for(var t=1;t<arguments.length;t++){var n=arguments[t]==null?{}:Object(arguments[t]),r=Object.keys(n);typeof Object.getOwnPropertySymbols==`function`&&(r=r.concat(Object.getOwnPropertySymbols(n).filter(function(e){return Object.getOwnPropertyDescriptor(n,e).enumerable}))),r.forEach(function(t){u(e,t,n[t])})}return e}function u(e,t,n){return t in e?Object.defineProperty(e,t,{value:n,enumerable:!0,configurable:!0,writable:!0}):e[t]=n,e}function d(e){return typeof e==`object`&&typeof e.name==`string`&&typeof e.theme==`string`&&(typeof e.icon==`object`||typeof e.icon==`function`)}function T(e,t,n){return n?a(e.tag,S({key:t},n,e.attrs),(e.children||[]).map(function(n,r){return T(n,`${t}-${e.tag}-${r}`)})):a(e.tag,S({key:t},e.attrs),(e.children||[]).map(function(n,r){return T(n,`${t}-${e.tag}-${r}`)}))}function E(e){return w(e)[0]}function D(e){return e?Array.isArray(e)?e:[e]:[]}var O=`
.anticon {
  display: inline-block;
  color: inherit;
  font-style: normal;
  line-height: 0;
  text-align: center;
  text-transform: none;
  vertical-align: -0.125em;
  text-rendering: optimizeLegibility;
  -webkit-font-smoothing: antialiased;
  -moz-osx-font-smoothing: grayscale;
}

.anticon > * {
  line-height: 1;
}

.anticon svg {
  display: inline-block;
}

.anticon::before {
  display: none;
}

.anticon .anticon-icon {
  display: block;
}

.anticon[tabindex] {
  cursor: pointer;
}

.anticon-spin::before,
.anticon-spin {
  display: inline-block;
  -webkit-animation: loadingCircle 1s infinite linear;
  animation: loadingCircle 1s infinite linear;
}

@-webkit-keyframes loadingCircle {
  100% {
    -webkit-transform: rotate(360deg);
    transform: rotate(360deg);
  }
}

@keyframes loadingCircle {
  100% {
    -webkit-transform: rotate(360deg);
    transform: rotate(360deg);
  }
}
`;function l(e){return e&&e.getRootNode&&e.getRootNode()}var A=function(){var n=p(),r=n.prefixCls,i=n.csp,a=e(),o=O;r&&(o=o.replace(/anticon/g,r.value)),t(function(){if(m()){var e=function(e){return function(e){return m()?l(e)instanceof ShadowRoot:!1}(e)?l(e):null}(a.vnode.el);(function(e,t){var n=arguments.length>2&&arguments[2]!==void 0?arguments[2]:{};(function(e,t){var n=_.get(e);if(!n||!function(e,t){return e&&e.contains?e.contains(t):!1}(document,n)){var r=x(``,t),i=r.parentNode;_.set(e,i),e.removeChild(r)}})(y(n),n);var r=function(e){var t=arguments.length>1&&arguments[1]!==void 0?arguments[1]:{};return b(y(t)).find(function(n){return n.getAttribute(v(t))===e})}(t,n);if(r)return n.csp&&n.csp.nonce&&r.nonce!==n.csp.nonce&&(r.nonce=n.csp.nonce),r.innerHTML!==e&&(r.innerHTML=e),r;var i=x(e,n);return i.setAttribute(v(n),t),i})(o,`@ant-design-vue-icons`,{prepend:!0,csp:i.value,attachTo:e})}})};c();var j=[`icon`,`primaryColor`,`secondaryColor`];function M(e){for(var t=1;t<arguments.length;t++){var n=arguments[t]==null?{}:Object(arguments[t]),r=Object.keys(n);typeof Object.getOwnPropertySymbols==`function`&&(r=r.concat(Object.getOwnPropertySymbols(n).filter(function(e){return Object.getOwnPropertyDescriptor(n,e).enumerable}))),r.forEach(function(t){N(e,t,n[t])})}return e}function N(e,t,n){return t in e?Object.defineProperty(e,t,{value:n,enumerable:!0,configurable:!0,writable:!0}):e[t]=n,e}var s=r({primaryColor:`#333`,secondaryColor:`#E6E6E6`,calculated:!1}),F=function(e,t){var n=M({},e,t.attrs),r=n.icon,i=n.primaryColor,a=n.secondaryColor,o=function(e,t){if(e==null)return{};var n=function(e,t){if(e==null)return{};for(var n={},r=Object.keys(e),i,a=0;a<r.length;a++)i=r[a],t.indexOf(i)>=0||(n[i]=e[i]);return n}(e,t),r,i;if(Object.getOwnPropertySymbols){var a=Object.getOwnPropertySymbols(e);for(i=0;i<a.length;i++)r=a[i],t.indexOf(r)>=0||Object.prototype.propertyIsEnumerable.call(e,r)&&(n[r]=e[r])}return n}(n,j),P=s;if(i&&(P={primaryColor:i,secondaryColor:a||E(i)}),function(e,t){`${t}`}(d(r),`icon should be icon definiton, but got ${r}`),!d(r))return null;var c=r;return c&&typeof c.icon==`function`&&(c=M({},c,{icon:c.icon(P.primaryColor,P.secondaryColor)})),T(c.icon,`svg-${c.name}`,M({},o,{"data-icon":c.name,width:`1em`,height:`1em`,fill:`currentColor`,"aria-hidden":`true`}))};function I(e,t){(t==null||t>e.length)&&(t=e.length);for(var n=0,r=Array(t);n<t;n++)r[n]=e[n];return r}function L(e){var t=function(e,t){return function(e){if(Array.isArray(e))return e}(e)||function(e,t){var n=e==null?null:typeof Symbol<`u`&&e[Symbol.iterator]||e[`@@iterator`];if(n!=null){var r=[],i=!0,a=!1,o,P;try{for(n=n.call(e);!(i=(o=n.next()).done)&&(r.push(o.value),r.length!==t);i=!0);}catch(e){a=!0,P=e}finally{try{!i&&n.return!=null&&n.return()}finally{if(a)throw P}}return r}}(e,t)||function(e,t){if(e){if(typeof e==`string`)return I(e,t);var n=Object.prototype.toString.call(e).slice(8,-1);if(n===`Object`&&e.constructor&&(n=e.constructor.name),n===`Map`||n===`Set`)return Array.from(e);if(n===`Arguments`||/^(?:Ui|I)nt(?:8|16|32)(?:Clamped)?Array$/.test(n))return I(e,t)}}(e,t)||function(){throw TypeError(`Invalid attempt to destructure non-iterable instance.
In order to be iterable, non-array objects must have a [Symbol.iterator]() method.`)}()}(D(e),2),n=t[0],r=t[1];return F.setTwoToneColors({primaryColor:n,secondaryColor:r})}F.props={icon:Object,primaryColor:String,secondaryColor:String,focusable:String},F.inheritAttrs=!1,F.displayName=`IconBase`,F.getTwoToneColors=function(){return M({},s)},F.setTwoToneColors=function(e){var t=e.primaryColor,n=e.secondaryColor;s.primaryColor=t,s.secondaryColor=n||E(t),s.calculated=!!n},P();var R=k({name:`InsertStyles`,setup:function(){return A(),function(){return null}}});P();var z=[`class`,`icon`,`spin`,`rotate`,`tabindex`,`twoToneColor`,`onClick`];function B(e,t){(t==null||t>e.length)&&(t=e.length);for(var n=0,r=Array(t);n<t;n++)r[n]=e[n];return r}function V(e){for(var t=1;t<arguments.length;t++){var n=arguments[t]==null?{}:Object(arguments[t]),r=Object.keys(n);typeof Object.getOwnPropertySymbols==`function`&&(r=r.concat(Object.getOwnPropertySymbols(n).filter(function(e){return Object.getOwnPropertyDescriptor(n,e).enumerable}))),r.forEach(function(t){H(e,t,n[t])})}return e}function H(e,t,n){return t in e?Object.defineProperty(e,t,{value:n,enumerable:!0,configurable:!0,writable:!0}):e[t]=n,e}L(C.primary);var U=function(e,t){var r,i=V({},e,t.attrs),a=i.class,o=i.icon,P=i.spin,c=i.rotate,k=i.tabindex,C=i.twoToneColor,w=i.onClick,f=function(e,t){if(e==null)return{};var n=function(e,t){if(e==null)return{};for(var n={},r=Object.keys(e),i,a=0;a<r.length;a++)i=r[a],t.indexOf(i)>=0||(n[i]=e[i]);return n}(e,t),r,i;if(Object.getOwnPropertySymbols){var a=Object.getOwnPropertySymbols(e);for(i=0;i<a.length;i++)r=a[i],t.indexOf(r)>=0||Object.prototype.propertyIsEnumerable.call(e,r)&&(n[r]=e[r])}return n}(i,z),m=p(),h=m.prefixCls,g=m.rootClassName,_=(r={},H(r,g.value,!!g.value),H(r,h.value,!0),H(r,`${h.value}-${o.name}`,!!o.name),H(r,`${h.value}-spin`,!!P||o.name===`loading`),r),v=k;v===void 0&&w&&(v=-1);var y=c?{msTransform:`rotate(${c}deg)`,transform:`rotate(${c}deg)`}:void 0,b=function(e,t){return function(e){if(Array.isArray(e))return e}(e)||function(e,t){var n=e==null?null:typeof Symbol<`u`&&e[Symbol.iterator]||e[`@@iterator`];if(n!=null){var r=[],i=!0,a=!1,o,P;try{for(n=n.call(e);!(i=(o=n.next()).done)&&(r.push(o.value),r.length!==t);i=!0);}catch(e){a=!0,P=e}finally{try{!i&&n.return!=null&&n.return()}finally{if(a)throw P}}return r}}(e,t)||function(e,t){if(e){if(typeof e==`string`)return B(e,t);var n=Object.prototype.toString.call(e).slice(8,-1);if(n===`Object`&&e.constructor&&(n=e.constructor.name),n===`Map`||n===`Set`)return Array.from(e);if(n===`Arguments`||/^(?:Ui|I)nt(?:8|16|32)(?:Clamped)?Array$/.test(n))return B(e,t)}}(e,t)||function(){throw TypeError(`Invalid attempt to destructure non-iterable instance.
In order to be iterable, non-array objects must have a [Symbol.iterator]() method.`)}()}(D(C),2),x=b[0],S=b[1];return n(`span`,V({role:`img`,"aria-label":o.name},f,{onClick:w,class:[_,a],tabindex:v}),[n(F,{icon:o,primaryColor:x,secondaryColor:S,style:y},null),n(R,null,null)])};U.props={spin:Boolean,rotate:Number,icon:Object,twoToneColor:[String,Array]},U.displayName=`AntdIcon`,U.inheritAttrs=!1,U.getTwoToneColor=function(){var e=F.getTwoToneColors();return e.calculated?[e.primaryColor,e.secondaryColor]:e.primaryColor},U.setTwoToneColor=L;export{U as t};